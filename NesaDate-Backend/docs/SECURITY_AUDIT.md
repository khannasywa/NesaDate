# NesaDate Backend Security Audit

- Audit date: 2026-12-14
- Scope: `NesaDate-Backend` application code, routes, configuration, migrations,
  tests, and locked PHP dependencies.
- Method: read-only static review plus `composer audit`; no penetration test,
  fuzzing, load test, or production-infrastructure review was performed.
- Framework: Laravel 13.46.0, PHP 8.3.6, Sanctum 4.
- Frontend: read-only compatibility review in
  `docs/FLUTTER_API_COMPATIBILITY.md`; no frontend code was changed.

This audit does **not** claim the application is vulnerability-free. It records
what was verified, what was found, and what remains open. Severity is an
assessment of impact and likelihood for a production deployment, not a formal
CVSS score.

## Executive summary

| Severity | Count | Status |
| --- | ---: | --- |
| Critical | 0 confirmed | — |
| High | 2 | 2 fixed in code (F-01: operational media migration still pending) |
| Medium | 5 | 5 fixed (F-06 with residual policy limitation) |
| Low / informational | 11 | 6 fixed (F-08, F-10, F-13, F-16, F-17 with campus limitation, F-18), 5 partially fixed (F-09, F-11, F-12, F-14 orphan residual, F-15), 0 open |
| Hardened in this task | 6 areas | Rate limiting (F-02), CORS (F-10), security headers (F-15, partial), token expiry/pruning + revoke-all (F-04), private media (F-01), story cleanup/scheduler |

The most important issues are:

1. Chat and story media are now stored on a **private disk** and served only
   through authenticated, authorized endpoints (F-01, fixed in code). Legacy
   files still on the public disk remain reachable through the authorized
   endpoint fallback until an operator runs `media:migrate-private` — that
   operational migration has **not** been run on real storage yet.
2. Rate limiting protects login, registration, and authenticated API traffic
   (F-02, fixed); Sanctum tokens expire after 30 days by default, are pruned
   daily, and can now all be revoked via `POST /api/logout-all` (F-04, fixed).
   Medium findings F-03, F-05, F-07 are fixed; F-06 is fixed with a residual
   policy limitation (pre-existing group members are not auto-removed when a
   block is created).
3. Remaining partially-fixed items are deployment/product decisions, not
   missing code paths: email verification exists but is not globally required
   (F-11), registration still distinguishes duplicate emails (F-12), local
   credential rotation and production debug settings remain operator work
   (F-09), and security headers still depend on proxy TLS/HSTS (F-15).

Status categories used below: **Fixed in code** (implementation present),
**Tested** (covered by the named Feature Tests), **Operational action
required** (F-01 storage migration on real data), **Partially fixed**
(F-09, F-11, F-12, F-14, F-15; F-06 residual limitation), **Not fixed** (none
remaining open). "Fixed" never means the audit is complete or the system is
vulnerability-free.

No critical issue (for example, unauthenticated remote code execution, SQL
injection, or a confirmed authentication bypass) was identified in the reviewed
code. Absence of a finding is not proof of absence.

## What was checked

| Area | Result |
| --- | --- |
| Authentication and token lifecycle | Sanctum bearer tokens, hashed passwords; throttling, 30-day token expiry, scheduled pruning, `POST /api/logout-all`, and email-verification flow added (verification available but not globally enforced). |
| Authorization / IDOR | All 73 API routes reviewed. Policies and explicit checks exist; the two moderation/group gaps (F-05, F-06) are now enforced in services. |
| Mass assignment | Attribute-based `Fillable` used; privileged columns excluded. Post authorship mismatch (F-07) fixed via relationship association. |
| Input validation | FormRequests and inline validation; target self-checks; MIME and size limits on uploads. |
| SQL injection | Eloquent/query builder used; no raw SQL built from user input. |
| Output/data exposure | Resources everywhere user data is returned; `NotificationResource`/`CommunityResource`/`CommunityPostResource` replaced raw model serialization (F-03 fixed). |
| File upload and storage | Type/size validation present; story/chat media on the private disk served via authorized endpoints (F-01 fixed in code; legacy public copies pending operational migration); cleanup path safety implemented. |
| CORS, headers, transport | Explicit CORS allowlist (empty by default, no wildcard); security headers middleware added; HTTPS/HSTS still depend on the proxy; debug enabled locally (F-09). |
| Rate limiting / abuse | `throttle` middleware with named `login`, `register`, and `api` limiters (read 120/min, write 60/min per user/IP). |
| Secrets and configuration | `.env` is gitignored but contains real local credentials; `APP_DEBUG=true` locally. |
| Logging | Cleanup logs failures without secrets; no user passwords/tokens logged in reviewed code. |
| Business logic | Blocks, matches, story visibility, conversation membership, community roles reviewed. |
| Dependencies | `composer audit --locked --no-dev` reported no advisories on the audit date. |
| Cleanup/scheduler | Command and schedule reviewed and hardened; eight feature tests added. |

## Findings

### F-01 — High — Private and chat media are stored on a public disk

**Evidence**

- `config/filesystems.php:41-45` defines the `public` disk rooted at
  `storage/app/public` with `visibility => public` and a public URL.
- `app/Services/StoryService.php:26` stores uploads with
  `$file->store('stories/'.$user->id, 'public')`.
- `app/Services/ChatService.php:189` stores chat images with
  `$image?->store('chat/messages', 'public')`.
- `app/Http/Resources/StoryResource.php:28` and
  `app/Http/Resources/MessageResource.php:32-33` expose direct
  `/storage/...` URLs.
- `app/Models/Story.php` supports `visibility` values `public`, `matches`,
  and `private`, and `StoryPolicy` enforces them only through API requests.
- `php artisan storage:link` creates `public/storage` → `storage/app/public`.

**Impact**

Anyone who obtains or guesses a media URL can fetch the file without a bearer
token. Story visibility (`private`/`matches`) and conversation membership are
not enforced for the underlying file. URLs can leak through screenshots, logs,
referrers, backups, or a shared device. Deleted-but-not-yet-cleaned media
remains reachable until cleanup.

**Recommendation**

- Store private/chat/story media on a private disk (or an object store with
  private ACLs).
- Serve media through an authenticated controller or short-lived signed URLs
  that authorize the viewer against the owning resource.
- Keep genuinely public assets (for example, public campus logos) on a separate
  public disk.
- Do not expose raw storage paths in API resources.

**Status:** FIXED IN CODE / OPERATIONAL MIGRATION PENDING. Story uploads
(`StoryService`) and chat images (`ChatService`) now store on the `private`
disk (`config/filesystems.php`, root `storage/app/private`, not web-accessible).
`StoryResource`/`MessageResource` (including nested story) expose `media_url`
pointing at authenticated endpoints — `GET /api/stories/{story}/media`
(`StoryPolicy::view`: owner/visibility/match/block) and
`GET /api/messages/{message}/media` (`ConversationPolicy::view`: active
membership) — implemented in `MediaController` with path-safety checks
(traversal/backslash/NUL/absolute rejected, missing file `404`). `media_path`
remains a storage-relative path key for compatibility and must never be
turned into a `/storage/...` URL client-side. A legacy public-disk fallback
inside the authorized endpoints keeps unmigrated media accessible only to
authorized users. **Operational action required:** run
`php artisan media:migrate-private` (`MigratePrivateMediaCommand`: copies only
DB-referenced `stories/`/`chat/messages/` files public→private, verifies each
copy by streaming **SHA-256 checksum**, and only then deletes the public copy;
a destination with different content is a conflict that is never overwritten
and never deletes the source; unreferenced files untouched; re-runs are
idempotent) on real storage — this has **not** been run against
production/development data yet, only tested with fake disks
(`PrivateMediaTest`, `MediaMigrationDryRunTest` — 9 tests including dry-run
classification, checksum conflicts, copy failure keeping the source, and
idempotency);
`media:migrate-private --dry-run` previews the same classification without
copying, deleting, or touching the database, and `media:audit-orphans`
(including `--show-paths --limit=N` relative-path listings) inventories
orphans read-only. Until it runs, legacy
public copies remain directly reachable via the old symlink and the fallback
must stay. Story cleanup deletes expired media from the private disk first,
then the legacy public disk.

### F-02 — High — No rate limiting on authentication or write endpoints

**Evidence**

- `routes/api.php:24-27` exposes `POST /register` and `POST /login` publicly and
  wraps the rest in `auth:sanctum`; no `throttle` middleware appears anywhere.
- `bootstrap/app.php:15-17` registers middleware without adding a rate limiter.
- No `RateLimiter::for(...)` configuration was found in the application.
- The route list shows only `api` and `auth:sanctum` middleware on API routes.

**Impact**

- Password guessing and credential stuffing against `/login`.
- Automated account creation and email enumeration against `/register`.
- Spam likes, messages, stories, community posts, reactions, and blocks.
- Expensive endpoints (discovery, feed, uploads) can be abused for resource
  exhaustion.

**Recommendation**

- Add named rate limiters (`login`, `register`, `api`/write, uploads) using
  per-IP plus per-account keys.
- Apply `throttle:` middleware to auth endpoints and authenticated write
  endpoints; return `429` with `Retry-After`.
- Consider exponential backoff/lockout for repeated failed logins and a CAPTCHA
  or proof-of-work for registration if abuse persists.
- Add monitoring/alerting for spikes.

**Status:** Fixed. `AppServiceProvider` defines `login` (5/min per email+IP,
20/min per IP), `register` (5/min, 20/hour per IP), and `api` (120/min reads,
60/min writes per user/IP) limiters; `routes/api.php` applies `throttle:login`,
`throttle:register`, and `throttle:api`. Exceeding a limit returns `429` with
`Retry-After`. A shared cache store is required for multi-server deployments.
Monitoring/alerting remains an operational follow-up.

### F-03 — Medium — Raw model serialization exposes user email and internal fields

**Evidence**

- `app/Models/User.php:18-19` hides only `password` and `remember_token`.
- `app/Http/Controllers/NotificationController.php:16,20,44` loads `actor` and
  returns notification models/paginators directly.
- `app/Http/Controllers/CommunityController.php:18,27,35,51,65` loads `owner`
  and returns raw community models/paginators.
- `app/Http/Controllers/CommunityPostController.php:18,42` loads `author` and
  returns raw post models.

The community member list is **not** part of this finding: it maps each member
to a curated array and serializes the user through
`PublicProfileResource` (`app/Http/Controllers/CommunityMemberController.php:25-37`).

**Impact**

Authenticated users can receive other users' `email`, `role`, `is_active`,
`last_active_at`, and other account columns through community,
notification-actor, and post-author payloads. This enables email harvesting and
reveals internal account state. It also makes response contracts unstable.

**Recommendation**

- Return `PublicProfileResource`/`UserResource` (or explicit DTOs) from every
  endpoint; never serialize `User` directly.
- Add a dedicated `NotificationResource`, `CommunityResource`, and
  `CommunityPostResource` (and optionally a `CommunityMemberResource`).
- Add tests asserting that `email` is absent from public payloads.

**Status:** Fixed. `NotificationResource`, `CommunityResource`, and
`CommunityPostResource` now curate nested users to `{id, name, profile}`
(profile via `PublicProfileResource`); the community-member `updateRole`
endpoint returns the same curated member mapping instead of
`fresh('user')`. List endpoints return resource-collection envelopes
(`data`/`links`/`meta`). Tests in `SecurityRemediationTest` assert email/`role`/
`password` absence from community, post, and notification payloads, while the
owner's own `/api/user` still returns their own email.

Final QA audit (73 routes, all 17 resources): no remaining raw Eloquent
serialization of another user's data was found on the audited paths —
likes/matches/favorites/blocked/conversations/messages/stories all render
other users through `PublicProfileResource`, and `email`/`password`/
`remember_token`/`is_active`/`last_active_at`/`email_verified_at` never
appear in those payloads (`PrivacyPayloadAuditTest`, 8 tests, recursive
whole-payload assertions). Email remains on own-account endpoints only
(`/api/user`, `/api/profile`, register/login responses). This audit does not
guarantee the backend is free of data leakage in every conceivable path.

### F-04 — Medium — Sanctum tokens never expire and cannot be globally revoked

**Evidence**

- Originally `config/sanctum.php:53` set `'expiration' => null`; it now reads
  `(int) env('SANCTUM_EXPIRATION', 60 * 24 * 30)` (30 days by default).
- `app/Http/Controllers/AuthController.php` issues one token named
  `auth-token` per login and never records a device.
- `AuthController::logout` deletes only the current token.
- `sanctum:prune-expired --hours=24` is now scheduled daily at 01:00 in
  `routes/console.php`, but no "logout all devices" endpoint exists yet.

**Impact**

A stolen token remains valid indefinitely unless the specific token row is
deleted. Users cannot revoke all sessions after a compromise. Tokens accumulate.

**Recommendation**

- Set a finite `expiration` appropriate to the client (for example, 30–90 days)
  and implement refresh or re-login.
- Add "revoke all tokens" and token listing/management.
- Schedule `sanctum:prune-expired`.
- Consider rotating tokens on sensitive actions.

**Status:** Fixed. Finite 30-day expiration and scheduled pruning are
implemented and tested, and `POST /api/logout-all` now revokes every token of
the authenticated account (other users' tokens untouched; regular `POST
/api/logout` still revokes only the current token). A per-device token
listing/management UI does not exist yet.

### F-05 — Medium — Community moderators can ban the owner (and themselves)

**Evidence**

- `app/Http/Controllers/CommunityMemberController.php:143-149` authorizes
  `manageMembers`, which includes `moderator`, `admin`, and `owner`
  (`app/Policies/CommunityPolicy.php:40-44`).
- `app/Services/CommunityService.php:81-90` updates the target membership to
  `banned` by `community_id`/`user_id` with no role, ownership, or self check.
- `community_members.role` and `communities.owner_id` are not reconciled by the
  ban operation.

**Impact**

A moderator can ban the owner or another higher-ranked member, leaving the
community owned by a banned account. A moderator can also ban themselves. This
is a privilege/role-integrity issue and can be used to disrupt a community.

**Recommendation**

- Define an explicit role hierarchy and enforce it in `banMember`: cannot ban
  the owner, cannot ban an equal/higher role, cannot ban self.
- Prevent the owner from being banned or removed without a prior ownership
  transfer.
- Add tests for each role combination.

**Status:** Fixed. `CommunityService::ensureCanModerate` enforces
owner > admin > moderator > member: self-ban returns `422`, banning the owner
returns `403`, and moderating an equal/higher-ranked member returns `403`
(ban and unban). `updateRole` can no longer rewrite the current owner's role
or the actor's own role. Covered by tests in `SecurityRemediationTest`
(moderator vs owner/self/admin/member, owner managing moderator, plain
member denied).

### F-06 — Medium — Blocked users can be added to group conversations

**Evidence**

- `app/Http/Requests/AddConversationMembersRequest.php:26-35` validates only
  active, non-deleted, non-self users.
- `app/Services/ChatService.php:336+` (`addMembers`) does not check
  `MatchingService::isBlockedBetween` before adding members.
- `ChatService::openDirect` and `ensureCanParticipate` do enforce blocks for
  direct conversations, and `ConversationPolicy::view` hides blocked direct
  chats — the group path is the gap.

**Impact**

A user who blocked somebody (or was blocked) can still be placed in the same
group chat by an admin/owner, exposing group messages and media to a person the
block was meant to exclude. It also conflicts with the documented intent that a
block stops interaction "in both directions" (`MatchingService::block`).

**Recommendation**

- Decide and document whether blocks apply to group membership.
- If they do, reject adding a blocked pair and consider removing existing
  memberships when a block is created.
- If they do not, state that explicitly in the product/security docs.

**Status:** Fixed with residual policy limitation. Blocks (either direction)
are now enforced when creating a group (any blocked pair among
owner/initial members → `403`, no conversation created), when adding members
(candidate blocked with actor/active member/new candidate → `403`), and when
syncing community membership into the community conversation (blocked user
gets community membership but is not added to the conversation). Direct-chat
enforcement was already present. **Limitation:** members who joined a group
*before* a block was created are not automatically removed, and group
participation is not re-checked against blocks for existing members — that
product decision is retained intentionally.

### F-07 — Medium (data integrity) — Community post `author_id` is silently discarded

**Evidence**

- `app/Models/CommunityPost.php:11-16` `#[Fillable]` excludes `author_id`; the
  class comment at line 23 says authorship should be set from the authenticated
  user.
- `app/Http/Controllers/CommunityPostController.php:34-40` passes `author_id`
  into `CommunityPost::create([...])`.
- The application does not enable
  `Model::preventSilentlyDiscardingAttributes()` (AppServiceProvider is empty),
  so Laravel discards the non-fillable attribute instead of throwing.

**Impact**

Created posts can have `author_id = null`. The author relation is empty, and the
author-only branch of `CommunityPolicy::updatePost`/`deletePost` cannot match, so
ordinary members may be unable to edit/delete their own posts. This is not a
privilege escalation (moderators/admins/owners can still act), but it is a
functional and auditability defect.

**Recommendation**

- Set the author explicitly after construction:
  `$post = new CommunityPost([...]); $post->author_id = $request->user()->id;`
  or allow `author_id` in the fillable list and never accept it from request
  input.
- Add a test asserting the author is persisted and can edit the post.

**Status:** Fixed. `CommunityPostController::store` sets authorship with
`$post->author()->associate($request->user())`; a client-supplied `author_id`
is ignored, so posts cannot be forged in another member's name. Additionally,
`Gate::policy(CommunityPost::class, CommunityPolicy::class)` is now registered
in `AppServiceProvider` (without it, `updatePost`/`deletePost` authorization
always denied). A test verifies the persisted author and that the author can
edit their post.

### F-08 — Low — Private community join has no approval path

**Evidence**

- `app/Http/Controllers/CommunityMemberController.php:60` sets `pending` for
  private communities.
- `routes/api.php` exposes join/leave/transfer/role/ban/unban but no
  approve/reject endpoint.
- `CommunityPolicy::view` only permits active members for private communities.

**Impact**

A user who requests to join a private community remains pending forever and has
no way to be approved through the API. This is a functional gap rather than a
direct vulnerability, but it can lead to inconsistent membership data.

**Recommendation**

- Add a moderator/admin approval endpoint with explicit authorization, or make
  private communities invite-only and document it.

**Status:** Fixed. `POST /communities/{community}/members/{userId}/approve`
and `.../reject` now exist (Gate `manageMembers` + `CommunityService` role
hierarchy): approve activates the pending membership and syncs it into the
community conversation; reject moves it to `left` (re-request allowed);
non-pending targets return `404`. Pending members still cannot view private
content or enter the conversation. Covered by `CommunityApprovalTest` (8 tests).

### F-09 — Low — Local environment enables debug mode and contains live credentials

**Evidence**

- `.env:4` sets `APP_DEBUG=true`; `.env:28` contains a populated
  `DB_PASSWORD` (value intentionally not reproduced here); `.env:3` contains an
  `APP_KEY`.
- `.gitignore` includes `.env`, so it is not tracked in the current repository.
- `.env.example` is safe and uses SQLite with empty secrets.

**Impact**

If a populated `.env` is copied to a server, debug mode can expose stack
traces, queries, paths, and environment values. A committed/leaked database
password or `APP_KEY` compromises the database and encrypted data.

**Recommendation**

- Production: `APP_DEBUG=false`, `APP_ENV=production`, unique secrets, HTTPS
  only, and secrets from a manager rather than a plain file where possible.
- Rotate the local database password and `APP_KEY` if they were ever shared.
- Add a deployment checklist/CI check that rejects `APP_DEBUG=true` in
  production.

**Status:** Partially fixed. Source/config verification is done and tested
(`ProductionSafetyTest`, 6 tests): `.env.example` contains only empty
placeholders for secret keys, `.env` variants are gitignored and `.env` is
not tracked, `config/app.php` defaults debug to `false`, production errors do
not leak stack traces (verified with `app.debug=false`), Boost/debug tooling
is dev-only, and no hardcoded credential literals exist in application code.
**Operational action required:** the local `.env` still enables debug and
holds real local credentials — rotate the local DB password/`APP_KEY` if they
were ever shared, and set `APP_DEBUG=false`, `APP_ENV=production`, HTTPS-only
in production. No secret values were changed or printed by this work.

### F-10 — Low — CORS defaults allow every origin

**Evidence**

- Originally there was no `config/cors.php` and Laravel's framework default
  (`allowed_origins => ['*']`) applied. An application `config/cors.php` now
  exists: `allowed_origins` is parsed from the `CORS_ALLOWED_ORIGINS`
  environment variable and defaults to an empty list (no wildcard),
  `allowed_methods`/`allowed_headers` are explicit allowlists, and
  `supports_credentials` remains `false`.
- Authentication uses bearer tokens, not cookies, for the mobile flow.

**Impact**

A malicious website can call the API from a browser. `supports_credentials` is
false, so ambient cookies are not sent, but a token exposed to browser
JavaScript could be used cross-origin. The wildcard also weakens origin-based
defense in depth.

**Recommendation**

- Publish `config/cors.php` and restrict `allowed_origins` to known web/admin
  origins; keep the mobile app token-based.
- Do not enable credentials with a wildcard origin.

**Status:** Fixed. Browser CORS is disabled unless an origin is explicitly
listed; the token-based mobile client does not need CORS. Operators must set
`CORS_ALLOWED_ORIGINS` for any web/admin origin.

### F-11 — Low — Email verification is not enforced

**Evidence**

- Registration (`app/Http/Controllers/AuthController.php` `register`) creates a
  user without sending a verification event or setting `email_verified_at`.
- Login (`AuthController.php:53-87`) checks password and `is_active` only.
- `routes/api.php:27` uses `auth:sanctum`, not `verified`.

**Impact**

Anyone can register with an email they do not control and use the account. This
weakens account recovery/identity assumptions and enables disposable-email
abuse (combined with F-02).

**Recommendation**

- If email identity matters, send a verification notification and require
  `verified` middleware for sensitive actions (or all app access).
- Otherwise document that email is only a login identifier.

**Status:** Partially fixed. `User` implements `MustVerifyEmail`;
registration sends a verification notification (failure is logged, not
fatal); `POST /api/email/verification-notification` (authenticated) resends
with a uniform `202`; `GET /api/email/verify/{id}/{hash}` validates the
signed, expiring, email-bound link (`403` invalid/expired/tampered, `404`
unknown user, idempotent success). `email_verified_at` cannot be forged via
request (not fillable, not in validated input). **Not done by design:**
the `verified` middleware is not applied globally — unverified accounts can
still use the API until a product decision enforces it; there is no
change-email endpoint, so reset-on-email-change is not yet applicable.
Production mail requires working SMTP/`MAIL_*` configuration (default `log`
driver does not deliver). Covered by `EmailVerificationTest` (8 tests).

### F-12 — Low — Account enumeration through login/registration responses

**Evidence**

- `AuthController.php:59-66` returns `422` for invalid credentials and
  `AuthController.php:68-74` returns `403` with a distinct message for an
  inactive account.
- `RegisterRequest` uses `unique:users,email`, so an existing address yields a
  field-specific validation error.

**Impact**

An attacker can distinguish existing/inactive accounts and registered emails,
aiding credential stuffing and phishing.

**Recommendation**

- Use a uniform invalid-credentials response for login and consider a generic
  registration conflict message plus rate limiting.
- Do not reveal whether an account is inactive to unauthenticated callers.

**Status:** Partially fixed. Login now returns one identical `422` body for
unknown email, wrong password, and inactive accounts (with a dummy bcrypt
check to reduce timing differences), and the verification resend endpoint
returns a uniform `202`. **Residual:** registration still distinguishes a
duplicate email (`422` field error) from success (`201`) — inherent to the
registration contract and mitigated by rate limiting; making it fully
uniform would require a fake-success contract change. No forgot-password
endpoint exists to audit. Covered by `EmailVerificationTest`.

### F-13 — Low — Story owner can like their own story

**Evidence**

- `app/Services/StoryService.php:72-80`: `isVisibleTo` returns `true` for the
  owner before visibility checks.
- `app/Policies/StoryPolicy.php:18-21`: `interact` delegates to `isVisibleTo`.
- `StoryController::like` authorizes `interact`.

**Impact**

Self-likes inflate engagement counters. No data breach or privilege escalation.

**Recommendation**

- Reject `interact` when `story->user_id === user->id`, or explicitly allow and
  document it as a product choice.

**Status:** Fixed. `StoryPolicy::interact` now requires a non-owner viewer
and `StoryService::like` independently aborts self-likes with `403`; no like
row or counter change is created. Owners can still remove a legacy self-like
via unlike. Covered by `StorySelfLikeTest` (5 tests).

### F-14 — Low — Deleted story media remains reachable until expiry cleanup

**Evidence**

- `StoryController::destroy` soft deletes the row only; it does not delete the
  file.
- `CleanupExpiredStoriesCommand` only selects `expires_at <= now()`, so a story
  deleted before expiry keeps its file (and public URL) until the original
  24-hour expiry window has passed.
- Media is on the public disk (F-01).

**Impact**

A user who deletes a story may still have the media accessible by URL for up to
the remaining lifetime of the story. Combined with the public disk, this
weakens deletion expectations.

**Recommendation**

- Delete media immediately on owner soft delete when no other story references
  it (reuse the cleanup command's shared-reference check), or move to private
  storage with authorization so an old URL stops working when the row is
  deleted.

**Status:** Partially fixed. Media is on the private disk behind authorized
endpoints (F-01), expired/deleted stories are never served (`403` expired,
`404` soft-deleted binding), and `StoryController::destroy` /
`ChatService::deleteMessage` now delete the underlying file immediately when
no non-trashed record still references it (shared-media safe, path-guarded).
Covered by `DeletedMediaSecurityTest` (12 tests). **Residual:** files that
become unreferenced/orphan outside that deletion path are not automatically
removed; `media:audit-orphans` inventories them read-only (active /
trashed-only / orphan private & public / legacy-public referenced / missing /
unsafe, optionally listing capped relative paths via `--show-paths --limit`)
but performs no deletion — orphan cleanup remains an operator decision
(`MediaAuditOrphansTest`, 6 tests). Status remains **Partially fixed** for
that reason.

### F-15 — Low — No application-level security headers or HTTPS enforcement

**Evidence**

- Originally `bootstrap/app.php` registered no security-header middleware.
  `app/Http/Middleware/SecurityHeaders.php` now sets
  `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`,
  `Referrer-Policy`, `Permissions-Policy`, and
  `X-Permitted-Cross-Domain-Policies` on every response, and HSTS only when
  the request is already HTTPS.
- No `Content-Security-Policy` exists in application code, and
  `APP_URL`/the public disk URL default to HTTP locally.

**Impact**

Protection depends entirely on the web server/proxy. Missing HSTS permits
downgrade attacks; missing headers reduce browser-side defense in depth.

**Recommendation**

- Terminate TLS at the proxy and redirect HTTP to HTTPS.
- Add HSTS (after verifying all subdomains), `X-Content-Type-Options: nosniff`,
  `Referrer-Policy`, and an appropriate CSP for any web surface.
- Document proxy/webserver responsibilities.

**Status:** Partially fixed. Application security headers are added; TLS
termination, HTTP-to-HTTPS redirect, and any CSP remain the reverse proxy's
responsibility (deployment).

### F-16 — Low — `avatar_path` accepts an arbitrary string

**Evidence**

- `UpdateProfileRequest` validates `avatar_path` as `nullable|string|max:512`
  but does not verify that it is an uploaded/owned file.
- `ProfileResource`/`PublicProfileResource` return the value; there is no avatar
  upload endpoint in this API.

**Impact**

A user can store an arbitrary path/URL in their profile. This is primarily a
data-integrity/abuse issue; it does not provide file read or code execution by
itself, but it can point at another public file or an external URL if a client
renders it.

**Recommendation**

- Once avatar upload exists, accept a file upload and store a generated path;
  ignore client-supplied paths.
- Validate scheme/host if external URLs are ever allowed.

**Status:** Fixed (validation + upload flow). `avatar_path` now
only accepts `avatars/{own_user_id}/{image}` with an image extension
(traversal, absolute paths, backslashes, URLs, other users' folders, and
story/chat directories are rejected with `422`); resources additionally
null-out legacy unsafe values instead of exposing them. The upload flow
now exists: `POST /profile/avatar` accepts an image file (≤ 2 MB,
jpg/jpeg/png/webp), stores it on the private disk under
`avatars/{user_id}/` with a server-generated name, deletes the previous
own avatar, and `GET /profile/avatar/media` serves only the caller's own
avatar. Covered by `ProfileAvatarSecurityTest` (8 tests) and
`AvatarAndAccountLifecycleTest` (avatar tests).

### F-17 — Low (functional) — `profile_visibility = matches` is unreachable in discover

**Evidence**

- `DiscoverController.php:50` excludes every existing match:
  `->whereNotIn('profiles.user_id', $matchedIds)`.
- `DiscoverController.php:65-68` then tries to include profiles whose
  `profile_visibility` is `matches` when the viewer is matched with them.

**Impact**

Profiles configured as visible to matches only can never appear in discover,
because matched users are removed before the visibility clause is applied. The
setting is effectively dead for discovery. This is a privacy-conservative
failure (nothing is over-exposed), but it is incorrect behavior.

**Recommendation**

- Decide whether matched profiles should be discoverable; if not, remove the
  dead branch and document that `matches` affects direct profile access only.
- Add a test for the intended matrix of visibility and match state.

**Status:** Fixed with campus compatibility limitation. The dead branch is
reachable: active matches are no longer blanket-excluded when
`profile_visibility = matches`, while matched public/campus profiles remain
excluded from discovery; inactive matches never qualify. Campus filtering is
now explicit in the query (same campus required when both ids are known;
exactly one side null → hidden). **Limitation:** when **both** campus ids are
null, profiles remain discoverable — the same permissive fallback
`PublicProfileResource` uses, retained for compatibility with existing
data/tests rather than tightened unilaterally. Covered by
`DiscoverPrivacyTest` (12 tests).

### F-18 — Low — Logout assumes a personal access token

**Evidence**

- `AuthController::logout` calls
  `$request->user()->currentAccessToken()->delete()`.
- Sanctum can authenticate requests through the stateful session guard, where
  the current access token is a `TransientToken` that does not implement
  `delete()`.

**Impact**

Logout may fail for session-authenticated callers. The intended mobile flow
uses bearer tokens, so this is a robustness issue rather than an auth bypass.

**Recommendation**

- Check the token type, or support both token deletion and session
  invalidation; add a test for the API token path.

**Status:** Fixed in code. `AuthController::logout` now deletes the current
token only when it is a `Laravel\Sanctum\PersonalAccessToken`, so
session-authenticated (`TransientToken`) callers no longer error. The API
token path is covered by existing logout tests; no dedicated session-guard
test exists. (Minor cleanup note: the instanceof guard currently appears
twice in `logout` — harmless, remove when next touching the file.)

## Controls that were verified as present

These are positive observations, not a guarantee that the related area is free
of defects.

- **Password handling:** `User` casts `password` to `hashed`; registration uses
  `Password::min(8)` with confirmation; login uses `Hash::check`.
- **Token storage:** Sanctum stores a hash of the token; the plain-text value is
  returned once.
- **Mass assignment:** attribute-based `Fillable` lists exclude `role`,
  `sender_id`, `owner_id`, `is_verified`, `is_pinned`, and similar privileged
  fields. `role` is set explicitly during registration.
- **Authorization coverage:** conversation access uses a policy plus service
  membership checks; story access uses a policy; community access uses a policy;
  match removal checks pair membership; notification/favorite/block operations
  are scoped to the authenticated user.
- **Block behavior:** blocks are bidirectional for discovery, feeds, likes,
  passes, favorites, direct chats, and match deactivation
  (`MatchingService`).
- **Direct-message privacy:** `allow_messages` (`everyone`/`matches`/`nobody`)
  and blocks are enforced when opening and sending in direct conversations.
- **Story replies:** the service verifies the story belongs to the other direct
  participant, is visible, and allows replies; the model enforces the
  `story_reply`/`story_id` invariant.
- **Input validation:** target-user endpoints reject self-targeting and
  inactive/deleted users; pagination is capped; message body is capped at 5,000
  characters; uploads use MIME allowlists and size limits (10 MB chat images,
  50 MB stories).
- **SQL injection:** no user-controlled raw SQL was found; Eloquent/query
  builder bindings are used.
- **Secrets in responses:** `password` and `remember_token` are hidden; no
  endpoint returns another user's password or token.
- **File cleanup:** the story cleanup command restricts deletion to `stories/`,
  rejects traversal/backslash/NUL paths, keeps shared files, tolerates missing
  files, and is idempotent.
- **Dependencies:** `composer audit --locked --no-dev` reported no security
  advisories on 2026-12-14. This covers locked Composer packages only.

## Fixes made in this task

Story cleanup/scheduler changes plus security hardening (rate limiting,
security headers, CORS allowlist, token expiry/pruning) were implemented.
A later security-remediation phase additionally fixed F-01 (private media,
operational migration pending), F-03 (resource serialization), F-04
(revoke-all endpoint), F-05 (community role hierarchy), F-06 (group block
enforcement, with residual limitation), F-07 (post authorship + policy
registration), and the F-18 logout token-type guard. See the per-finding
statuses above.

### Story cleanup hardening

`app/Console/Commands/CleanupExpiredStoriesCommand.php` now:

- selects expired stories with `withTrashed()` so orphaned media from
  user-deleted rows is retried;
- soft deletes untrashed expired rows instead of force deleting them, preserving
  referential integrity with `messages.story_id` (`ON DELETE SET NULL`);
- deletes media only when the path is a non-empty string under `stories/`;
- refuses paths containing backslashes, `..`, or NUL bytes and paths with
  leading/trailing whitespace;
- retains a file still referenced by another non-trashed story row;
- tolerates a missing file without failing the run;
- logs per-story and media-deletion failures and returns a non-zero exit code
  if any failure occurred;
- processes rows in chunks of 100.

### Scheduler

`routes/console.php` schedules `stories:cleanup` daily at 00:00 with
`withoutOverlapping()` using the installed Laravel 13 scheduler API:

```php
Schedule::command('stories:cleanup')->daily()->withoutOverlapping();
```

### Tests added

`tests/Feature/StoryCleanupCommandTest.php` contains eight tests covering:

1. soft delete + media deletion for an expired story;
2. missing media file handling;
3. shared media retained while another non-trashed story references it;
4. shared media deleted once all referencing stories are trashed;
5. media cleanup for an already soft-deleted expired story;
6. idempotency (second run deletes nothing, preserves `deleted_at`);
7. refusal to delete files outside `stories/`;
8. daily `0 0 * * *` schedule with `withoutOverlapping`.

The tests use `Storage::fake('public')` and the SQLite in-memory test database.

### Security hardening

- `app/Providers/AppServiceProvider.php` defines `api`, `login`, and
  `register` rate limiters; `routes/api.php` applies them (429 +
  `Retry-After` on excess).
- `app/Http/Middleware/SecurityHeaders.php` (registered in
  `bootstrap/app.php`) adds nosniff/DENY/referrer/permissions headers and
  HSTS on HTTPS requests only.
- `config/cors.php` restricts browser CORS to explicit
  `CORS_ALLOWED_ORIGINS` (empty by default, no wildcard, no credentials).
- `config/sanctum.php` sets a 30-day default expiration
  (`SANCTUM_EXPIRATION`), and `routes/console.php` schedules
  `sanctum:prune-expired --hours=24` daily at 01:00 with
  `withoutOverlapping()`.

`tests/Feature/SecurityHardeningTest.php` contains seven tests covering login
throttling, registration throttling, read/write limit headers, security
headers, CORS allow/deny, token expiry, and the pruning schedule.

### Security remediation phase (F-01, F-03–F-07, F-18)

- **F-01 (fixed in code, migration pending):** private disk + `MediaController`
  authorized downloads + `media:migrate-private` command (see F-01 status).
  `PrivateMediaTest` (12 tests) covers unauthenticated/unauthorized denial,
  owner/member access, story visibility incl. `matches`, missing/traversal
  paths, public-URL non-serving, legacy fallback, migration, and cleanup of
  private media.
- **F-03 (fixed):** `NotificationResource`/`CommunityResource`/
  `CommunityPostResource` + curated member mapping; payload tests assert no
  other-user email leakage.
- **F-04 (fixed):** `POST /api/logout-all` revokes all of the caller's tokens.
- **F-05 (fixed):** `CommunityService` role hierarchy for ban/unban and
  update-role bypass closure.
- **F-06 (fixed with limitation):** block enforcement on group creation,
  add-members, and community-conversation sync; pre-existing members are not
  auto-removed.
- **F-07 (fixed):** author association from the authenticated user +
  `Gate::policy(CommunityPost::class, CommunityPolicy::class)` registration.
- **F-18 (fixed in code):** logout token-type guard.

`SecurityRemediationTest` contains 20 tests (72 assertions) for F-03–F-07.
Full suite after remediation: 149 passed, 692 assertions (two consecutive
runs). Story cleanup now resolves media on the private disk first, then the
legacy public disk; its 8 existing tests pass unchanged.

### Phase 2–3 remediation (F-08, F-09, F-11–F-14, F-16, F-17)

- **F-14 (partially fixed):** story/message deletion now removes unreferenced media
  immediately (shared-reference checked); expired/deleted media is never
  served. `DeletedMediaSecurityTest` (12 tests). Orphan files outside that
  path remain residual (inventoried read-only by `media:audit-orphans`).
- **F-16 (fixed, validation):** `avatar_path` restricted to
  `avatars/{own_user_id}/{image}`; legacy unsafe values nulled in responses.
  `ProfileAvatarSecurityTest` (8 tests).
- **F-17 (fixed with limitation):** Discover query enforces visibility in
  SQL, including reachable active-match visibility; both-campus-null
  compatibility fallback retained. `DiscoverPrivacyTest` (12 tests).
- **F-08 (fixed):** community approve/reject endpoints with hierarchy.
  `CommunityApprovalTest` (8 tests).
- **F-11/F-12 (partially fixed):** verification flow + uniform login/resend
  responses; no global `verified` enforcement; register still reveals
  duplicates. `EmailVerificationTest` (8 tests).
- **F-13 (fixed):** self-like rejected in policy and service.
  `StorySelfLikeTest` (5 tests).
- **F-09 (partially fixed):** config/source production-safety verified and
  tested (`ProductionSafetyTest`, 6 tests); credential rotation and
  production debug settings remain operator actions.
- **Full-stack completion additions:** avatar upload/own-media download
  (`POST /profile/avatar`, `GET /profile/avatar/media`), uniform password
  reset (`POST /forgot-password` 202, `POST /reset-password` revokes all
  tokens), password-confirmed account deletion (`DELETE /user`), and the
  owner-only story viewers list (`GET /stories/{story}/views`, public
  profiles only). Covered by `AvatarAndAccountLifecycleTest` (8 tests).
  Residual: password-reset emails use Laravel's default reset link, which
  targets a web URL — production must point it at a real landing page or
  app deep link before relying on emailed links.

Full suite after Phase 3: 211 passed, 958 assertions (two consecutive runs).

### Final core QA (F-03 completion, coverage, allow_messages)

- **F-03 finalized:** whole-surface payload audit across all 73 routes
  (`PrivacyPayloadAuditTest`, 8 tests) — see F-03 status above.
- **Notification/community coverage added** (`NotificationCommunityCoverageTest`,
  6 tests): duplicate-like notification prevention, mutual-match
  notifications once, `notify_messages=false` respected through the message
  API, reaction idempotency/replacement, author post soft-delete, and
  community soft-delete.
- **`allow_messages` consistency — Partially fixed (documented decision):**
  the DB default for a settings row is `matches`, while the runtime fallback
  for accounts *without* a settings row is `everyone` (identical in
  `ChatService::openDirect` and `ensureCanParticipate`). Registered accounts
  always receive a settings row, so the fallback only affects legacy rows
  without settings; it is retained for data compatibility rather than
  silently locking those accounts out. `AllowMessagesTest` (8 tests)
  codifies everyone/matches/nobody, missing-settings fallback, DB default,
  block in both directions, and send-time re-checks. No migration or data
  change was made.
- Full suite after this QA: **236 passed, 1181 assertions** (verified by a
  fresh run; includes 3 further tests from the F-13/F-09 phase).

### Phase 5 — media inventory & migration safety (recovery review)

Found on disk from the prior session (preserved as-is; ownership: OpenCode 1):

- `MediaAuditOrphansCommand` (`media:audit-orphans`): read-only inventory of
  managed prefixes (`stories/`, `chat/messages/`) on private and legacy
  public disks — active-referenced, trashed-only-referenced, orphan counts.
  Performs no moves/deletions.
- `MigratePrivateMediaCommand` gained `--dry-run`: reports would-migrate /
  already-in-private (identical checksum / private-only) / checksum
  conflicts / missing / unsafe / failures without copying/deleting.
  Destination handling is checksum-based (SHA-256): differing content is a
  conflict that is never overwritten and never deletes the source; source
  deletion happens only after copy verification. `media:audit-orphans`
  supports `--show-paths --limit=N` capped relative-path listings.
- Tests: `MediaAuditOrphansTest` (6), `MediaMigrationDryRunTest` (9).
- No evidence in this review that either command was run against real
  storage: `storage/app` contains only `.gitignore` files, so the F-01
  operational migration and any orphan cleanup remain **pending** (NOT
  VERIFIED on real data). F-14 therefore stays **partially fixed**.
- Fresh full-suite runs (WSL Ubuntu-24.04, PHP 8.3.6, SQLite in-memory):
  **251 passed, 1256 assertions** (two consecutive runs; this supersedes the
  236/1181 and 239/1191 figures above as the latest local result); it says
  nothing about production data.
- Pint check on the four Phase-5 files only (`--test`, read-only): 3 style
  issues in 3 files — not fixed here (backend ownership); the earlier
  whole-repo Pint PASS does not cover these new files.

## Privacy enforcement (OpenCode 1, backend)

**Implemented (verified in code):** `app/Http/Resources/PublicProfileResource` enforces `profile_visibility` (owner always allowed; `public/campus/matches/private`, default `campus` when no settings row) and respects `show_age`/`show_campus` where profile/settings relations are loaded. When disallowed, responses return a minimized profile object with `profile_hidden: true` and sensitive fields nulled. Related controllers were adjusted to eager-load settings/profile relations used by this resource (e.g. likes/matches/conversations/messages/community member listing paths). Privacy-focused Feature Tests were added in `tests/Feature/LikeMatchApiTest.php`, `tests/Feature/ConversationApiTest.php`, `tests/Feature/MessageApiTest.php`, and `tests/Feature/CommunityApiTest.php`.

**Partially implemented / compatibility:** `profile_visibility = campus` still uses a permissive compatibility fallback in some cases where campus data is missing (to avoid breaking existing behavior/tests); strict “deny when campus unknown” is not fully enforced yet. `profile_visibility = matches` behavior depends on active match checks where implemented; coverage across all profile-exposing endpoints is incomplete. `show_campus=false` is enforced in `PublicProfileResource` for exposed campus fields there, but any non-resource ad-hoc payloads were not exhaustively audited.

**Test coverage gaps:** no comprehensive automated matrix yet for campus same/different under strict rules, matches matched/unmatched across every endpoint, `show_campus=false` everywhere, missing/null settings across all endpoints, and blocked-user + privacy interactions end-to-end. Privacy should be treated as defense-in-depth in progress.

**Client note:** Flutter (and any client) must handle `profile_hidden: true` and nullable/hidden profile fields in profile-bearing responses.

## Prioritized remediation plan

### Before any production exposure

1. ~~Move private/chat/story media off the public disk and authorize media
   reads (F-01).~~ Done in code — **operational:** run
   `media:migrate-private` on real storage, verify, then retire the legacy
   public fallback.
2. ~~Add rate limiting to login/register and write endpoints (F-02).~~ Done.
3. Set `APP_DEBUG=false`, rotate local credentials, and enforce HTTPS/HSTS
   at the proxy (F-09, F-15 remaining deployment work).
4. ~~Restrict CORS origins (F-10).~~ Done (set `CORS_ALLOWED_ORIGINS` if a web
   client is ever used).
5. ~~Token expiration, pruning, and revoke-all (F-04).~~ Done.

### Next

6. ~~Replace raw model responses with resources/DTOs and add payload tests
   (F-03).~~ Done.
7. ~~Fix community role hierarchy and owner protection (F-05).~~ Done.
8. ~~Enforce block behavior for group membership (F-06).~~ Done, with the
   residual limitation that pre-existing members are not auto-removed.
9. ~~Fix community post authorship (F-07).~~ Done.
10. ~~Add private-community approval (F-08).~~ Done.

### Follow-up

11. Decide whether to globally enforce `verified`, configure production SMTP,
    and address register-duplicate enumeration (F-11, F-12 residuals).
12. ~~Immediate media deletion on story/message delete (F-14).~~ Done for the
    delete path; orphan-file cleanup remains open (`media:audit-orphans` is
    inventory-only).
13. ~~Self-like rule (F-13) and discover-visibility matrix (F-17).~~ Done
    (campus-null compatibility retained).
14. ~~Avatar-path validation (F-16); logout robustness (F-18).~~ Done in
    code, including the avatar upload endpoint (`POST /profile/avatar`).

## Residual risk and audit limitations

- This was a static, read-only review. No exploit attempts, authenticated
  multi-user testing, race-condition testing, file-upload fuzzing, or
  infrastructure review were performed.
- The Flutter client has no API integration, so client-side token storage,
  transport security, certificate pinning, and deep-link handling could not be
  assessed for an integrated system.
- `composer audit` checks known advisories in locked PHP packages; it does not
  prove the absence of vulnerable code paths and does not cover the operating
  system, web server, MySQL, Flutter, or Gradle dependencies.
- The frontend's local storage of profile data and photos in
  `SharedPreferences` is documented in the compatibility audit; it was not
  changed.
- Items marked "Open" remain residual risk. The backend should not be described
  as vulnerability-free until they are addressed and re-tested.
