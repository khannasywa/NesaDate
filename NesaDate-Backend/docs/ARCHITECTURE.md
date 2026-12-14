# NesaDate Backend Architecture

This document describes the backend as implemented in this repository. It
covers the request lifecycle, layers, authorization, persistence, file storage,
scheduling, and testing. It deliberately avoids describing features that do not
exist.

## Runtime and framework

- Laravel Framework **13.46.0** (`composer.lock`), constrained by
  `laravel/framework: ^13.17`.
- PHP **^8.3**.
- Laravel Sanctum **4** for bearer-token API authentication.
- PHPUnit **12** for tests.
- The application bootstrap is the Laravel 11+ style `bootstrap/app.php`; there
  is no `app/Http/Kernel.php` and no `app/Console/Kernel.php`.

`bootstrap/app.php` registers:

- `routes/web.php` (welcome page),
- `routes/api.php` (73 API routes, automatically prefixed with `/api`),
- `routes/console.php` (scheduler and the `inspire` closure command),
- health endpoint `/up`,
- JSON exception rendering for `api/*` and requests that expect JSON.

One custom middleware is registered: `SecurityHeaders` is appended globally
and adds nosniff/DENY/referrer/permissions headers (HSTS on HTTPS only).
Rate limiting uses Laravel's built-in `throttle` middleware with named
limiters (`api`, `login`, `register`) defined in `AppServiceProvider`.
CORS is configured explicitly in `config/cors.php` from
`CORS_ALLOWED_ORIGINS` (empty by default; no wildcard).

## Request lifecycle

```
HTTP request
  -> public/index.php
  -> bootstrap/app.php
  -> global middleware (framework defaults + SecurityHeaders)
  -> route matching in routes/api.php
  -> throttle:login / throttle:register (auth endpoints)
  -> auth:sanctum + throttle:api (all other API routes)
  -> FormRequest validation (where used)
  -> Controller
       -> Gate/Policy authorization (where used)
       -> Service (business rules, transactions)
       -> Eloquent model / query builder
       -> JsonResource / response()->json()
  -> JSON response or JSON exception rendering
```

### Authentication

- `POST /api/register` creates `users`, `profiles`, and `user_settings` rows in
  a transaction. The `role` column is set explicitly to `user`; it is not
  mass-assignable.
- `POST /api/login` verifies the password with `Hash::check` and issues a
  Sanctum personal access token. Unknown email, wrong password, and inactive
  accounts all return the identical `422` body (dummy bcrypt check when the
  account does not exist) so responses cannot be used for account
  enumeration. The plain-text token is returned once.
- All other API routes use `auth:sanctum`. Tokens are stored hashed in
  `personal_access_tokens`.
- `POST /api/logout` deletes the current access token (only when it is a
  `PersonalAccessToken`; session `TransientToken`s are tolerated).
- `POST /api/logout-all` deletes **all** tokens of the authenticated account.
- Tokens expire after `SANCTUM_EXPIRATION` minutes (default 30 days,
  `config/sanctum.php`); expired tokens are pruned by the daily
  `sanctum:prune-expired` schedule.

#### Email verification lifecycle

- `User` implements `MustVerifyEmail`. Registration creates the account
  unverified (`email_verified_at = null`; the column is not fillable and
  cannot be forged from a request) and sends Laravel's verification
  notification (mail failure is logged, registration still succeeds).
- `POST /api/email/verification-notification` (authenticated) resends the
  link with a uniform `202` response whether the account is verified or not.
- `GET /api/email/verify/{id}/{hash}` (`verification.verify`) is a public
  signed link (`signed` + `throttle:10,1`); the controller re-checks
  `sha1(email) === hash` and marks the address verified idempotently.
- The `verified` middleware exists but is **not applied globally**: email is
  currently a login identifier, and enforcing verification everywhere is a
  pending product decision. Production delivery requires real SMTP
  (`MAIL_*`); the default `log` mailer does not deliver.

There is no password-reset endpoint, social login, or refresh token.

## Layers

### Routes

`routes/api.php` is the complete API surface. Routes are grouped by module and
almost entirely inside one `auth:sanctum` group. Route-model binding is used
for `Story`, `Conversation`, `Message`, `MatchModel`, `Community`,
`CommunityPost`, `Notification`, and `User` where applicable.

There are no admin routes and no versioned API prefix beyond `/api`.

### Controllers (`app/Http/Controllers`)

Controllers are thin. They:

1. receive validated data from FormRequests or inline `$request->validate()`;
2. call `Gate::authorize` where a policy exists;
3. delegate business logic to a service;
4. load relations and return a resource or a JSON envelope.

`ResolvesPagination` centralizes `per_page` validation (`1..50`, default 15) for
several list endpoints. Some endpoints use fixed page sizes instead.

Controllers with direct query logic:

- `DiscoverController` builds the discovery query in SQL (so pagination
  totals only count visible profiles) and applies visibility, gender,
  block, pass, and match filters. Visibility: `public` always;
  `campus`/missing-settings only for the same campus (both-null campus
  keeps the documented compatibility fallback shared with
  `PublicProfileResource`; exactly one null side is hidden); `matches`
  only with an active mutual match (matched users are otherwise excluded
  from discovery); `private` never. `show_age`/`show_campus` are then
  applied field-wise by `PublicProfileResource`.
- `CommunityController` and community member/post endpoints perform direct
  queries but serialize through resources (`CommunityResource`,
  `CommunityPostResource`, curated member mapping).
- `NotificationController` queries the custom notifications table directly
  and serializes via `NotificationResource`.
- `MediaController` serves private story/chat media files after policy
  authorization (see File storage).

### Form requests (`app/Http/Requests`)

Validation is split between FormRequests and inline controller validation:

- FormRequests: register/login, profile/interests, likes/passes/favorites/
  blocks targets, conversation creation/membership, message sending, story
  upload.
- Inline validation: settings update, community create/update, community role
  transfer, community posts, reactions, discover/message pagination.

FormRequests generally return `authorize(): true`; authorization is enforced in
controllers, services, or policies. `TargetUserRequest` and `BlockUserRequest`
exclude self-targeting and require an active, non-deleted user.

`UpdateProfileRequest::prepareForValidation` normalizes UI labels (`boy`,
`girl`, `both`, Indonesian terms) into the stored `male`/`female`/`everyone`
values.

### Services (`app/Services`)

| Service | Responsibility |
| --- | --- |
| `MatchingService` | Likes, mutual match activation, passes, unmatch, blocks, block lookups, canonical pair IDs. Uses transactions and unique-constraint recovery. |
| `ChatService` | Direct/group conversations, membership lifecycle, messages, read cursors, roles, system messages, story-reply validation, block and `allow_messages` enforcement. Group creation and add-members reject blocked pairs (`MatchingService::isBlockedBetween`, both directions). |
| `CommunityService` | Community creation (including its group conversation), slug/username uniqueness, member-to-conversation sync (skips syncing users blocked with an active conversation member), private-community pending approval/rejection, ban/unban with role-hierarchy enforcement, ownership transfer. |
| `StoryService` | Story upload to the private disk (cleanup on failure), visibility rules, feed query, views/likes (self-like rejected in service as well as policy), media deletion on story/command cleanup, engagement decoration. |
| `NotificationService` | Creates custom notification rows and respects per-type notification settings; skips self-notifications. |

Services are constructor-injected. Several use `DB::transaction` for
multi-table changes. `ChatService` and `CommunityService` coordinate chat
membership with community membership, but `community_members` remains the
source of truth for community access.

### Models (`app/Models`)

Laravel 13 attribute-based configuration is used:

- `#[Fillable([...])]` defines mass-assignable attributes.
- `#[Hidden([...])]` hides sensitive attributes during serialization.

Sensitive or privileged columns are intentionally not fillable:

- `User::$role` (set explicitly during registration),
- `Message::$sender_id` (set by `ChatService`),
- `Community::$owner_id` and `is_verified` (set by services),
- `CommunityPost::$author_id` and `is_pinned` (author set via
  `$post->author()->associate($authenticatedUser)` in the controller;
  pinning is a moderator action).

Models use soft deletes where history/referential integrity matters: `User`,
`Story`, `Message`, `Community`, and `CommunityPost`. `MatchModel` is named to
avoid PHP's reserved `match` keyword but maps to the `matches` table.

Scopes: `User::active`, `Story::active` (`expires_at > now()`),
`Message::visible`, `MatchModel::active`, `Like::active`
(`withdrawn_at IS NULL`), `Community::public`, `CommunityMember::active`.

### Resources (`app/Http/Resources`)

Resources define most API response shapes:

- `UserResource` (account + loaded profile/settings),
- `ProfileResource` (own profile),
- `PublicProfileResource` (other users, honors `show_age`/`show_campus`),
- `LikeResource`, `MatchResource`, `FavoriteResource`, `BlockedUserResource`,
- `ConversationResource`, `ConversationMemberResource`, `MessageResource`,
- `StoryResource`, `NotificationResource`, `CommunityResource`,
  `CommunityPostResource`, `CampusResource`, `InterestResource`,
- `UserSettingResource`.

Nested users in `NotificationResource` (actor), `CommunityResource` (owner),
and `CommunityPostResource` (author) are curated to `{id, name, profile}`
with the profile rendered by `PublicProfileResource`; raw `User` models are
never serialized there, so other users' `email`/`role`/`password` cannot leak
through those payloads. List endpoints for notifications/communities/posts
return standard resource-collection envelopes (`data`/`links`/`meta`).
`StoryResource`/`MessageResource` `media_url` values are authenticated API
endpoint URLs (`media.story`/`media.message` routes), not storage URLs.

## Authorization model

Authorization is a mix of policies, gates, and explicit checks.

### Policies

Laravel policy discovery maps models to `App\Policies\*Policy`:

- `ConversationPolicy`
  - `view`: active membership; direct conversations also require no block.
  - `send`: same as view.
  - `manageMembers`: group admin/owner.
  - `updateRoles`: group owner.
  - `deleteMessage`: sender, or group admin/owner.
- `StoryPolicy`
  - `view`: `StoryService::isVisibleTo` (unexpired, owner,
    block-aware, `public` or `matches`).
  - `interact`: visible **and** not the owner (self-like rejected;
    `StoryService::like` enforces this again defensively).
  - `delete`: owner only.
- `CommunityPolicy`
  - `view`: public, or active member for private.
  - `create`: any authenticated user.
  - `update`: active moderator/admin/owner.
  - `delete`: active owner/admin.
  - `manageMembers`: active moderator/admin/owner.
  - `updateMemberRole`: active owner/admin.
  - `createPost` / `react`: active member (any role).
  - `updatePost` / `deletePost`: active member who is the author, or
    moderator/admin/owner.

`AppServiceProvider` defines the rate limiters and explicitly registers
`Gate::policy(CommunityPost::class, CommunityPolicy::class)` — post
authorization (`updatePost`/`deletePost`) lives on `CommunityPolicy`, and
without the mapping Gate would find no policy for `CommunityPost` and always
deny. Other policies are found by Laravel's model-to-policy discovery.

### Explicit checks

- `MatchController::destroy`: authenticated user must be one of the pair.
- `FavoriteController` / `BlockedUserController`: queries scoped to the
  authenticated user.
- `NotificationController`: `user_id` ownership checks on mark-read/delete.
- `ChatService`: membership, role hierarchy, block rules (group creation and
  add-members reject blocked pairs; direct chats already enforced), and
  direct-message privacy settings. `allow_messages` resolution is identical
  in `openDirect` and `ensureCanParticipate`: the settings row value wins
  (DB default `matches` for registered accounts); accounts without a
  settings row fall back to `everyone` (documented legacy compatibility,
  codified by `AllowMessagesTest`).
- `MatchingService`: blocks are bidirectional and withdraw likes/deactivate
  matches.
- `StoryService`: block and visibility filters on feed/show/view/like.
- `CommunityService::ensureCanModerate`: ban/unban role hierarchy
  (owner > admin > moderator > member; no self-ban, owner never bannable),
  plus block-aware conversation sync.
- `MediaController`: story media via `StoryPolicy::view`, chat media via
  `ConversationPolicy::view`, with defensive stored-path validation.

## Data model

Migrations are in `database/migrations`. Foreign keys, unique constraints, and
indexes are defined in the schema.

### Identity and profile

- `users` — account, `role`, `is_active`, `last_active_at`, soft deletes.
- `profiles` — one per user (`user_id` primary key): nickname, age, gender,
  connection preference, campus, academic data, avatar path, bio, location,
  discoverability, completion timestamp. The user's own profile includes the
  account relation.
- `user_settings` — one per user (`user_id` primary key): visibility, message
  and story-reply permissions, notification toggles, screen-time limits, quiet
  hours.
- `campuses`, `interests` — reference data, seeded.
- `user_interests` — many-to-many user/interests.
- `user_photos` — additional photo rows (no upload endpoint is exposed).

### Discovery and safety

- `likes` — `(sender_id, receiver_id)` unique, `withdrawn_at` for soft
  withdrawal.
- `passes` — `(user_id, passed_user_id)` unique.
- `matches` — canonical pair via `user_low_id < user_high_id` (enforced by
  schema/CHECK where supported), status, matched/unmatched metadata.
- `favorites` — self-favorite prevented by CHECK on MySQL.
- `blocked_users` — bidirectional effects in services; self-block prevented by
  CHECK on MySQL.

### Chat

- `conversations` — `type` (`direct`/`group`), optional `name`, `avatar_path`,
  `created_by_id`, unique `direct_key` for direct chats, optional
  `community_id`, last-message pointer.
- `conversation_members` — pivot with role, joined/left timestamps, read
  cursor, favorite/mute flags.
- `messages` — text/image/story-reply/system, body, media path, story/reply
  references, soft deletes. `story_id` uses `ON DELETE SET NULL`, so stories are
  soft deleted rather than force deleted. Model events enforce the
  story-reply/story_id invariant.

### Stories

- `stories` — media path/type, caption, duration, visibility, `expires_at`,
  soft deletes.
- `story_views` — unique story/viewer.
- `story_likes` — unique story/user.

### Communities

- `communities` — owner, slug/username uniqueness, category, privacy, soft
  deletes.
- `community_members` — composite `(community_id, user_id)` pivot with role and
  status (`active`, `pending`, `left`, `banned`).
- `community_posts` — community, nullable author, category, title, body,
  optional media, pin flag, publish time, soft deletes.
- `community_post_reactions` — post/user reaction pivot.

### Notifications

The application uses a custom `notifications` table (`user_id`, `type`, `title`,
`body`, JSON `data`, `actor_id`, `read_at`) rather than Laravel's polymorphic
notification schema. `User::notifications()` is overridden intentionally.

## File storage

Private user media (stories, chat attachments) uses the **`private` disk**
(`config/filesystems.php`, root `storage/app/private`, visibility `private`,
no web URL and no storage symlink):

- Story uploads go to `stories/{userId}/...` on the private disk via
  `StoryService::store`; chat images to `chat/messages/...` via
  `ChatService::sendMessage`. Failed writes delete the just-uploaded file
  from the private disk.
- `MediaController` serves files only through authenticated endpoints:
  - `GET /api/stories/{story}/media` — `Gate::authorize('view', $story)`
    (`StoryPolicy::view` → `StoryService::isVisibleTo`).
  - `GET /api/messages/{message}/media` — `Gate::authorize('view', $conversation)`
    (`ConversationPolicy::view`: active membership, blocked direct chats denied).
- Stored paths are validated defensively before serving (empty/whitespace,
  backslash, NUL, `..`, absolute paths → `404`); missing files → `404`.
  Responses are binary files with detected `Content-Type` and
  `X-Content-Type-Options: nosniff`.
- `media_url` in `StoryResource`/`MessageResource` (incl. nested story) is
  the absolute URL of these API endpoints. `media_path` stays as a
  storage-relative path for compatibility — clients must never build
  `/storage/{media_path}` from it.
- **Legacy fallback:** if a file is not on the private disk, the endpoints
  (and story cleanup) fall back to the `public` disk so unmigrated media
  remains accessible **only** through the authorized endpoints. Legacy public
  copies are still directly reachable via the `public/storage` symlink until
  migrated.
- **Migration:** `php artisan media:migrate-private`
  (`MigratePrivateMediaCommand`, manual — not scheduled) copies only
  DB-referenced media under `stories/` and `chat/messages/` from public to
  private. Each path is classified by streaming **SHA-256 checksum**:
  source-only → copy, verify checksum, then delete the public copy;
  both sides with identical checksum → verified identical, delete source;
  both sides with different checksum (same or different size) →
  **conflict**: never overwritten, source kept; destination-only →
  already present; neither side → missing. Copy/verification failures
  keep the source and exit non-zero, as do conflicts and unsafe paths.
  Unreferenced public files are never touched, and re-running is
  idempotent. `--dry-run` runs the same classification and reports planned
  actions without copying, deleting, or changing the database. Tested with
  fake disks; running it against real storage is an operator step that has
  not been performed yet.
- **Orphan inventory:** `php artisan media:audit-orphans`
  (`MediaAuditOrphansCommand`, manual — not scheduled) is read-only — it
  counts, per disk (private/legacy public), managed-prefix files that are
  actively referenced, referenced only by trashed records, or
  unreferenced/orphan, plus legacy-public referenced files still awaiting
  migration, DB-referenced files missing from both disks, and
  unsafe/unmanaged DB paths. Shared references (active or trashed) are
  counted once and never classified as orphans. `--show-paths` lists
  relative paths per category capped by `--limit` (default 20); absolute
  filesystem paths are never printed. It never moves or deletes files;
  orphan remediation remains an operator decision.
- Genuinely public assets remain on the separate `public` disk
  (`storage/app/public`, served via the `public/storage` symlink from
  `php artisan storage:link`).

## Story cleanup and scheduling

`app/Console/Commands/CleanupExpiredStoriesCommand.php`:

- signature/description via PHP attributes (`#[Signature]`,
  `#[Description]`);
- iterates expired stories with `withTrashed()` and `chunkById(100)`;
- soft deletes untrashed expired rows;
- deletes media only for existing files under `stories/`, resolving the
  **private disk first** and falling back to the legacy public disk;
- retains files still referenced by another non-trashed story row;
- rejects unsafe paths (backslashes, `..`, NUL, whitespace-padded, outside
  `stories/`);
- logs story and media-deletion failures and returns a failure exit code if any
  operation failed.

`routes/console.php` schedules it daily with overlap protection:

```php
Schedule::command('stories:cleanup')->daily()->withoutOverlapping();
```

The scheduler requires the standard `php artisan schedule:run` cron entry (or
`schedule:work` locally). It is not a queue job and there is no queue worker
requirement for this command.

## Testing

- `phpunit.xml` sets `DB_CONNECTION=sqlite`, `DB_DATABASE=:memory:`, array
  cache/session, sync queue, and array mail. Tests do not touch the development
  MySQL database.
- Feature tests use `RefreshDatabase`.
- `StoryCleanupCommandTest` uses `Storage::fake('public')` and verifies the
  cleanup and schedule contract.
- `PrivateMediaTest` (12 tests) covers private-media authorization, legacy
  fallback, migration, and cleanup of private media.
- `DiscoverPrivacyTest` (12), `CommunityApprovalTest` (8),
  `EmailVerificationTest` (8), `StorySelfLikeTest` (7), and
  `ProductionSafetyTest` (7) cover the Phase-3 findings (F-17, F-08,
  F-11/F-12, F-13, F-09).
- `PrivacyPayloadAuditTest` (8) recursively asserts whole-payload privacy
  across likes/matches/favorites/blocks/conversations/messages/stories;
  `AllowMessagesTest` (8) codifies the `allow_messages` matrix including
  the missing-settings fallback; `NotificationCommunityCoverageTest` (6)
  covers duplicate-notification prevention, message-notification opt-out,
  reaction idempotency, and post/community soft-delete.
- `SecurityRemediationTest` (20 tests, 72 assertions) covers F-03 payloads,
  F-04 revoke-all, F-05 hierarchy, F-06 group blocks, and F-07 authorship.
- Phase-5 media safety: `MediaAuditOrphansTest` (6 tests) covers the
  read-only inventory (active, trashed-only, shared, orphan, missing,
  unsafe) including `--show-paths`/`--limit` output;
  `MediaMigrationDryRunTest` (9 tests) covers dry-run immutability,
  checksum conflicts (same-size and different-size), copy failure keeping
  the source, destination-only handling, and migration idempotency.
- There are no browser/E2E tests in this repository.

## Current architectural limitations

- The API is synchronous; there is no broadcasting/realtime layer, queue-based
  delivery, or push notification integration. Notifications are database rows.
- The Flutter client consumes only the authentication foundation so far
  (Dio client, secure token storage, session restore via `GET /user`,
  logout/logout-all, verification resend); feature screens still run on
  local state.
- Legacy media still on the public disk is served through the authorized
  endpoints' fallback until `media:migrate-private` is run on real storage;
  the fallback cannot be retired before that migration.
- Group members who joined before a block existed are not auto-removed when
  a block is created (retained product decision).
- Rate limiting, token expiry, and revoke-all (`POST /api/logout-all`) are
  configured; email verification exists but is not globally enforced, and
  there is no refresh-token flow or per-device token listing.
- Register still distinguishes duplicate emails (`422` vs `201`); login and
  verification-resend responses are uniform.
- Discover/campus visibility keeps the both-campus-null compatibility
  fallback (see Discover above).
- Production safety is verified in tests (debug default off, production
  errors hide stack traces, dev-only tooling excluded from production
  dependencies), but deployment still requires `APP_DEBUG=false`,
  `APP_ENV=production`, rotated local credentials, HTTPS/HSTS at the proxy,
  and real SMTP for verification mail.
