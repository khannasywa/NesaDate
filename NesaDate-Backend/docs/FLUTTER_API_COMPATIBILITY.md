# Flutter API Compatibility Audit

- Date: 2026-12-14
- Backend: `NesaDate-Backend` (Laravel 13.46, 79 API routes)
- Frontend: `NesaDate-Frontend` (Flutter)
- Result: **Fully integrated (Phases 6A–6E + full-stack completion).**
  Auth, profile/onboarding, discover (+passes), likes/matches/favorites/
  blocked users, chat (by `conversationId`), stories, notifications,
  communities (directory, join/pending, posts, reactions), settings,
  avatar upload/download, password reset, and account deletion are wired
  to the backend. Local data remains only as an offline fallback when a
  server load fails (legacy chat history/profiles are never mixed into
  server-mode screens) and for demo content with no backend endpoint
  (e.g. on-boarding illustrations). Realtime is **polling-free**: there
  is no WebSocket/push in this stack, so new messages/notifications appear
  on refresh/navigation — not claimed as realtime.

No frontend files were modified for the original audit. Findings are recorded for the
frontend workstream; Phase 6A implementation notes below describe what has
since been implemented in `NesaDate-Frontend`.

## Method and evidence

The review searched the frontend for network libraries, HTTP calls, URLs,
token storage, JSON model parsing, and route usage. Key evidence:

- `pubspec.yaml` dependencies are only `flutter`, `cupertino_icons`,
  `image_picker`, and `shared_preferences`. There is no `http`, `dio`,
  `chopper`, `retrofit`, `web_socket_channel`, or GraphQL package.
- `lib/main.dart` imports only `dart:math`, `dart:convert`, Flutter,
  `image_picker`, `shared_preferences`, and `flutter/services`. It does not
  import an HTTP library.
- A search of `lib/` for `http`, `https`, `Uri`, `localhost`, `Authorization`,
  `Bearer`, `fromJson`, and API path fragments found no network calls. The only
  JSON use is local persistence in `chat_history.dart` (encode/decode of local
  chat maps).
- `lib/login_screen.dart:24-31`: the login button validates the form and
  navigates to `BasicInfoScreen`; no credentials are submitted anywhere.
- `lib/app_state.dart:22-87`: profile fields and the profile photo are stored in
  `SharedPreferences` under `profile_*` keys. The photo is Base64-encoded.
- `lib/chat_history.dart:4,42-50,350-385`: chat history is stored locally under
  `nesadate_chat_history_<roomId>`, where `roomId` is derived from a display
  name plus a personal/group flag.
- `lib/community_channel.dart:3-31`: joined communities are stored as a list of
  organization **names** in `SharedPreferences`.
- `lib/chat_content.dart:7-22,23-58`: story names and story counts are hard-coded
  lists/switch statements; story images are asset paths.
- `android/app/src/main/AndroidManifest.xml` has no `INTERNET` permission. The
  debug manifest does include it for Flutter tooling, but a release build would
  need an explicit network permission before any API integration.
- No API base URL, environment flavor, certificate configuration, or network
  security config exists in the frontend.

## Backend contract notes relevant to Flutter (privacy)

- Public/other-user profile payloads may include `profile_hidden: true` with many fields null/empty when the viewer is not allowed to view that profile under current privacy rules (backend enforcement is in progress; behavior is compatibility-oriented in some cases). Clients must treat `profile_hidden` as a signal to show a restricted/hidden UI state.
- Profile fields such as `age`, `campus`, `faculty`, `study_program`, `enrollment_year`, and related display data may be `null` depending on owner settings (`show_age`, `show_campus`) and visibility. Do not assume non-null values for other users’ profiles.
- Do not rely on undocumented fields; prefer explicit handling of nulls and the `profile_hidden` flag when integrating.

## Route-by-route compatibility

At the initial audit, frontend search found no callers for any of the 73
backend API routes at that time (79 exist now). Since Phase 6A, the authentication routes
(`POST /register`, `POST /login`, `GET /user`, `POST /logout`,
`POST /logout-all`, `POST /email/verification-notification`) are called by
the new auth services; `GET /email/verify/{id}/{hash}` is opened from the
email link in a browser, not by the app. Every other route below remains
**unreferenced** by the Flutter app:

```
POST   /api/register
POST   /api/login
GET    /api/user
POST   /api/logout
POST   /api/logout-all
POST   /api/email/verification-notification
GET    /api/email/verify/{id}/{hash}
GET    /api/settings
PATCH  /api/settings
GET    /api/profile
PUT    /api/profile
PATCH  /api/profile
PUT    /api/profile/interests
POST   /api/onboarding/complete
GET    /api/campuses
GET    /api/interests
GET    /api/discover
POST   /api/likes
GET    /api/likes/sent
GET    /api/likes/received
POST   /api/passes
GET    /api/matches
DELETE /api/matches/{match}
GET    /api/favorites
POST   /api/favorites
DELETE /api/favorites/{user}
GET    /api/blocked-users
POST   /api/blocked-users
DELETE /api/blocked-users/{user}
GET    /api/conversations
POST   /api/conversations/direct
POST   /api/conversations/group
GET    /api/conversations/{conversation}
GET    /api/conversations/{conversation}/messages
POST   /api/conversations/{conversation}/messages
POST   /api/conversations/{conversation}/read
POST   /api/conversations/{conversation}/members
PATCH  /api/conversations/{conversation}/members/{userId}
DELETE /api/conversations/{conversation}/members/{userId}
DELETE /api/messages/{message}
GET    /api/messages/{message}/media
GET    /api/stories/feed
POST   /api/stories
GET    /api/stories/{story}
POST   /api/stories/{story}/views
POST   /api/stories/{story}/likes
DELETE /api/stories/{story}/likes
DELETE /api/stories/{story}
GET    /api/stories/{story}/media
GET    /api/notifications
GET    /api/notifications/unread-count
POST   /api/notifications/read-all
POST   /api/notifications/{notification}/read
DELETE /api/notifications/{notification}
GET    /api/communities
POST   /api/communities
GET    /api/communities/{community}
PATCH  /api/communities/{community}
DELETE /api/communities/{community}
GET    /api/communities/{community}/members
POST   /api/communities/{community}/join
DELETE /api/communities/{community}/leave
POST   /api/communities/{community}/transfer-owner
PATCH  /api/communities/{community}/members/{userId}
POST   /api/communities/{community}/members/{userId}/approve
POST   /api/communities/{community}/members/{userId}/reject
POST   /api/communities/{community}/members/{userId}/ban
POST   /api/communities/{community}/members/{userId}/unban
GET    /api/communities/{community}/posts
POST   /api/communities/{community}/posts
PATCH  /api/community-posts/{post}
DELETE /api/community-posts/{post}
POST   /api/community-posts/{post}/reactions
DELETE /api/community-posts/{post}/reactions
```

`PUT` and `PATCH /api/profile` share one route registration; both are listed
because both verbs are accepted.

## Compatibility gaps

### 1. HTTP/API layer — implemented in Phase 6A (foundation)

Implemented in `NesaDate-Frontend`:

- **Dio client** (`lib/core/network/api_client.dart`): one configured
  `baseUrl` from `API_BASE_URL` (`--dart-define`, default
  `http://10.0.2.2:8000/api` for the Android emulator; production builds must
  pass the real HTTPS URL — nothing production is hardcoded), connect/receive
  timeouts, JSON headers, and a Bearer interceptor.
- **Error mapping**: responses are converted to a typed `ApiException`
  (`401/403/404/422` with per-field errors/`429`/`5xx`/transport), see §8.
- **Safe logging**: only method, path, and status are logged — never
  headers, bodies, passwords, or tokens.

Still open: retry policy for idempotent GETs, request cancellation,
multipart upload wiring in screens (story/chat images), and repositories
for feature screens (only auth services exist so far). The backend has no
versioned prefix beyond `/api`, so the base URL remains configurable.

### 2. Authentication and token storage

The backend expects `Authorization: Bearer <token>` from Sanctum.
`POST /api/login` returns `token` and `token_type`; every protected route then
requires the header.

**Phase 6A implementation status:** login and register are wired to the real
backend (`lib/services/auth_service.dart`, `lib/services/session_controller.dart`);
the token is stored in `flutter_secure_storage` (never SharedPreferences);
the splash screen restores the session via `GET /user` and routes to the
main shell when authenticated; `401` clears the token and local profile
state; logout (`POST /logout`) and logout-all (`POST /logout-all`) are
available from the profile screen and clear local session state; the
login dialog offers verification resend when the account is unverified.
Remaining limitations: no refresh token exists (30-day expiry ⇒ re-login),
secure-storage behaviour on a physical device is not yet device-verified,
and a successful login still lands on the onboarding flow (`BasicInfoScreen`)
rather than the main shell.

- send credentials to `POST /api/login` and handle `422`. Login failures are
  deliberately uniform: unknown email, wrong password, and deactivated
  accounts all return the same `422` body ("Email atau password salah"), so
  the UI must not branch on an inactive-account message (there is none);
- persist the token in platform secure storage (Keychain/Keystore), not plain
  `SharedPreferences`;
- attach the header via one interceptor;
- handle `401` by clearing the session and returning to login;
- call `POST /api/logout` (current device only) and clear local state;
- for "log out everywhere", call `POST /api/logout-all`, which revokes **all**
  tokens of the account — every device must then log in again;
- decide refresh/re-login behavior. The backend expires tokens after
  `SANCTUM_EXPIRATION` minutes (default 30 days, `config/sanctum.php`), so
  the client must handle `401` after expiry by re-logging in.

Registration (`POST /api/register`) does not return a token. The client must
log in after a successful registration.

Email verification: registration sends a verification email automatically
(accounts start unverified; `GET /api/user` exposes `email_verified_at`).
The client should surface verification status and offer resend via
`POST /api/email/verification-notification` (authenticated, uniform `202`).
The emailed link is a **signed backend URL**
(`GET /api/email/verify/{id}/{hash}`, expires after 60 minutes) — opening it
in a browser verifies the account and returns a JSON `200`
(`403` expired/tampered, `404` unknown user). Verification is **not**
currently required to use the API (no global `verified` enforcement), so do
not hard-block unverified users unless the product decision changes.
Production delivery requires backend SMTP configuration; with the default
`log` mailer no email actually arrives.

### 3. Envelope and DTO mismatch

The frontend uses ad-hoc maps and static objects. The backend has several
response shapes:

- resource object directly (`GET /user`, profile, story show);
- `{message, data}` for mutations;
- `{data, links, meta}` for resource collections — including notifications,
  communities, and community posts (these previously returned raw Laravel
  paginators with models serialized directly; they now use
  `NotificationResource`/`CommunityResource`/`CommunityPostResource`);
- `{data, meta:{per_page,has_more,next_before_id}}` for messages;
- binary file bodies for `GET /api/stories/{id}/media` and
  `GET /api/messages/{id}/media`.

The client needs typed DTOs and a parser per shape. It cannot assume every
response is wrapped in `data`, and it must not assume pagination always has the
same fields. Notable examples:

- `GET /api/user` returns the user object at the top level.
- `GET /api/notifications` returns a resource envelope whose items carry a
  curated `actor` (`{id, name, profile}`) — never the actor's email. The same
  curation applies to community `owner` and post `author`.
- `GET /api/conversations/{id}/messages` returns messages in ascending display
  order with `meta.has_more`/`meta.next_before_id`, not `links`/`meta` from a
  paginator.

### 4. Identity model: names versus IDs

The frontend identifies people and rooms by display name:

- `ChatHistoryStore.roomId(name, isGroup)` normalizes a name into a string ID
  (`chat_history.dart:42-50`).
- Joined communities are stored by organization name
  (`community_channel.dart:3-31`).
- Stories are keyed by name (`chat_content.dart:7-22`).
- Favorites/blocks are stored under room IDs derived from names.

The backend identifies everything by numeric IDs and canonical keys:

- `users.id`, `profiles.user_id`;
- `conversations.id`, `conversation_members.user_id`;
- `stories.id`, `communities.id`, `community_posts.id`;
- direct chats use a canonical `direct_key` (`min:max`).

Integration must migrate local name-keyed data to backend IDs. Name collisions,
renames, and duplicate display names will otherwise corrupt chat/favorite/block
state. Local data migration or a reset strategy is required.

### 5. Field mapping

| Frontend local state | Backend field / shape |
| --- | --- |
| `AppState.nickname` (String) | `profile.nickname` |
| `AppState.age` (String) | `profile.age` (integer 1–120) |
| `AppState.gender` (`Boy`/`Girl`) | `profile.gender` (`male`/`female`; request normalization accepts labels) |
| `AppState.connectionPreference` (`Boy`/`Girl`/`Both`) | `profile.connection_preference` (`male`/`female`/`everyone`) |
| `AppState.campus` (display string) | `profile.campus_id` + loaded `campus` object |
| `AppState.faculty`, `program`, `year` | `profile.faculty`, `study_program`, `enrollment_year` |
| `AppState.interests` (list of names) | `profile.interests` (list of `{id,name,...}`) and `PUT /profile/interests` with IDs |
| `AppState.photoAsset` / `photoBytes` | `profile.avatar_path` (string only; no upload endpoint) |
| `allStoryNames`, `storyCountFor` | `GET /stories/feed` → `Story.user.profile` |
| `chat.name`, `chat.group` | `Conversation.id`, `Conversation.type`, `other_user` |
| Local message maps `{text, mine, sender}` | `MessageResource` (`body`, `is_mine`, `sender`, `type`, `media_url`, timestamps) |
| Local favorite room IDs | `POST/DELETE /favorites` with the other user's `user_id` |
| Local blocked room IDs | `POST/DELETE /blocked-users` with `user_id` |
| Local joined community names | `GET /communities`, `POST /communities/{id}/join` |

The backend returns ISO-8601 timestamps (`created_at`, `expires_at`,
`matched_at`, etc.). The frontend currently has no date parsing or relative-time
formatting for API data.

Discover notes for the client: `GET /discover` enforces
`profile_visibility` in its query — `matches`-only profiles now appear
**only** when an active mutual match exists (no match → absent, not merely
hidden fields), `campus` profiles require the same campus when both sides
have one (both-null keeps a compatibility fallback), and `meta.total` only
counts visible profiles. Story likes: liking your own story returns `403`
(no record created) — the UI should hide/disable the like action on own
stories instead of treating it as a server error.

### 6. Pagination and infinite scrolling

The frontend renders fixed local lists. Backend listings paginate:

- default 15 or 20 items per page (module-dependent);
- `per_page` is capped at 50 (or 100 for messages);
- message history uses `before_id`/`next_before_id`, not page numbers;
- discovery, likes, matches, favorites, blocks, conversations, stories,
  notifications, communities, and community posts all use the standard
  `{data, links, meta}` resource envelope (notifications/communities/posts
  are fixed at 20/page; their `meta`/`links` now match the other listings).

The client needs cursor/page state per screen, deduplication, empty/loading/end
states, and pull-to-refresh. A single generic `Paginated<T>` abstraction will not
cover the message endpoint's cursor contract without an adapter.

### 7. Media URLs and uploads

- Backend story upload: `multipart/form-data` `POST /api/stories` with `media`
  (image/video, max 50 MB).
- Backend chat image: `multipart/form-data` `POST
  /api/conversations/{id}/messages` with `type=image` and `image` (max 10 MB).
- Backend responses expose absolute `media_url` values that are now
  **authenticated API endpoints**, not storage URLs:
  `GET /api/stories/{id}/media` for stories and
  `GET /api/messages/{id}/media` for chat attachments (the nested `story`
  object in a message uses the story endpoint; for a `reply_to` attachment
  use its `reply_to_id` with the message endpoint).
- Story/chat media is stored on a **private disk**. The client must request
  these URLs **with the `Authorization: Bearer <token>` header** (e.g. via the
  configured HTTP client or `Image.network` `httpHeaders`) and handle
  `401` (session expired — clear token, return to login), `403` (not allowed
  by story visibility / conversation membership / block), and `404` (gone,
  missing file, or expired story).
- `media_path` is a storage-relative path, **not** a URL. Never construct
  `/storage/{media_path}` or any public URL from it.
- **Migration note:** legacy media still on the public disk is served through
  the same authorized endpoints via a fallback until an operator runs
  `php artisan media:migrate-private` on real storage. The client contract
  (authenticated `media_url` endpoints) is the same before and after that
  migration; do not build client logic on the public-disk fallback URLs.
  `media:migrate-private --dry-run` and the read-only
  `media:audit-orphans` inventory are operator tools only — no client change.
- The backend has **no avatar/photo upload endpoint**. `PUT /api/profile` accepts
  only an `avatar_path` string. The frontend's image picker/Base64 flow cannot be
  mapped without a new endpoint or an explicit decision to keep avatars local.
- There is no community post media upload endpoint, even though the
  `community_posts` table has `media_path`.

### 8. Error handling

The backend returns JSON errors. Since Phase 6A the client's `ApiException`
maps status + server message + per-field `errors` centrally; the table below
is the required client behaviour per status:

| Status | Client behavior |
| --- | --- |
| `401` | Clear token, return to login. |
| `403` | Show authorization/block/inactive message; do not retry blindly. |
| `404` | Treat resource as gone; refresh lists. |
| `422` | Display field errors from `errors`; keep form state. |
| `429` | Back off using `Retry-After`. Rate limiting is active: login 5/min per email+IP, register 5/min per IP, authenticated reads 120/min and writes 60/min per user/IP. |
| `5xx` | Show retry UI and log a correlation ID if available. |

Messages are largely Indonesian; the client should display them as provided or
map known cases, not assume English.

### 9. Realtime and notifications

The backend stores notifications in a database table and has no broadcasting,
WebSocket, SSE, or push integration. Chat messages are also persisted only. The
frontend currently simulates chat locally.

If real-time chat/notifications are required, the client cannot poll the
existing API alone without a decided interval and unread-count strategy. Options:

- polling `GET /notifications/unread-count` and conversation/message endpoints;
- adding backend broadcasting/push (outside this audit's scope);
- a hybrid: polling while foregrounded, push for background.

### 10. Android/iOS networking permissions and transport

- `android.permission.INTERNET` is now present in the **main** manifest
  (added in Phase 6A).
- For local HTTP development, Android cleartext and iOS App Transport Security
  exceptions may be required. Production must use HTTPS.
- If a web build is used, CORS applies; the backend now defaults to no
  browser origins and only allows origins listed in `CORS_ALLOWED_ORIGINS`
  (see security audit F-10). A web build must have its origin allowlisted.

### 11. Local data privacy

The frontend stores profile fields, a Base64 profile photo, chat histories,
favorites, blocks, and joined community names in `SharedPreferences`. This is
plain local storage, not secure storage. Once real accounts exist, this creates
duplicate sources of truth and a privacy risk on shared devices. Integration
should:

- move tokens to secure storage;
- avoid Base64 photos in preferences;
- define cache eviction on logout;
- migrate or discard local seeded chat data so it does not appear as real data.

## Backend capabilities the UI expects but the API does not expose

| UI need | Current backend status |
| --- | --- |
| Profile photo upload | No endpoint; only `avatar_path` string. |
| Private community approval | Join creates `pending`; moderators/admins/owner approve or reject via `POST /communities/{id}/members/{userId}/approve|reject`. The client must handle pending membership (no private content/conversation access until approved). |
| Community post media | Table column exists; no upload endpoint. |
| Story viewer list | Only `views_count`; no list of viewers. |
| Real-time chat/notifications | No broadcasting/push/SSE. |
| Password reset | No route. |
| Email verification | Routes exist (`verification.send` resend + signed `verification.verify`); not globally enforced. Production needs SMTP. |
| Account deletion | No route. |
| Report/abuse flow | No route (block exists). |

These are product/API gaps, not frontend defects.

## Recommended integration order

1. Add a network/client layer with configurable base URL and secure token
   storage; implement register/login/logout and `GET /user`.
2. Add DTOs and response parsers for auth, profile, reference data, and the
   standard resource/paginator envelopes.
3. Replace local profile state with `GET/PUT /profile`, `PUT
   /profile/interests`, and `GET /settings`; keep local state only as a cache.
4. Move discovery, likes, passes, matches, favorites, and blocks to the API;
   migrate name-keyed local records to user IDs.
5. Move chat and stories to the API; implement multipart uploads, message
   cursors, unread counts, and read receipts.
6. Move notifications and communities to the API; add pagination, join/leave,
   and moderation flows (blocked by the private-approval gap).
7. Add contract tests (fixtures from real responses), error mapping, and a
   privacy review of local caches.
8. Before release, add the release INTERNET permission, HTTPS-only configuration,
   and a decision on realtime delivery.

## Verdict

The backend is internally coherent and documented, and Phase 6A has turned
the Flutter app into an API client for authentication only (Dio +
secure storage + session restore + verification resend, covered by fake-
adapter unit tests in `test/api_foundation_test.dart`). Feature screens
still run on local state: the remaining compatibility risks are name-based
identity, envelope/pagination handling per screen, Bearer-authenticated
media loading, and the absence of an avatar upload endpoint. No feature
endpoint beyond auth should be considered client-verified until it is wired
and exercised against a real backend.
