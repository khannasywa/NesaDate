# NesaDate API Reference

This document describes the routes that actually exist in `routes/api.php` for
the installed application. It was written from the controllers, form requests,
resources, services, and policies in this repository — not from an intended or
future design.

- Base path: `/api`
- Local base URL: `http://127.0.0.1:8000/api`
- Authentication: Sanctum bearer token (`Authorization: Bearer <token>`)
- Request/response format: JSON (`Accept: application/json`)
- API routes are stateless; cookies/CSRF are not required for the mobile-style
  token flow.

## Authentication

Register and login are the only public endpoints. Every other route is inside
the `auth:sanctum` + `throttle:api` group in `routes/api.php`; register/login
carry their own `throttle:register` / `throttle:login` limiters. The two media
download endpoints below are also inside the authenticated group.

### `POST /register`

Creates a user, an empty profile with the nickname defaulted to the submitted
name, and default settings in one transaction. It does **not** return a token.

| Field | Rules |
| --- | --- |
| `name` | required string, max 255 |
| `email` | required email, max 255, unique |
| `password` | required string, min 8, confirmed (`password_confirmation`) |

`201 Created`:

```json
{
  "message": "Registrasi berhasil.",
  "data": { "id": 1, "name": "...", "email": "...", "role": "user", "...": "..." }
}
```

The `data` object is a `UserResource` with `profile` and `settings` loaded.
Validation failures return `422`.

### `POST /login`

| Field | Rules |
| --- | --- |
| `email` | required email |
| `password` | required string |

`200 OK`:

```json
{
  "message": "Login berhasil.",
  "data": { "id": 1, "name": "...", "email": "...", "...": "..." },
  "token": "1|plain-text-token",
  "token_type": "Bearer"
}
```

- Invalid credentials, unknown email, and deactivated accounts all return the
  **same** `422` body (`{"message":"Email atau password salah.","errors":{"email":["Email atau password salah."]}}`)
  so login responses cannot be used to enumerate accounts. (Previously a
  deactivated account returned a distinct `403`.)
- The plain-text token is shown only once; only its hash is stored.
- Registration sends an email-verification notification; accounts start
  unverified (`email_verified_at = null`, exposed via `GET /user`). There is
  no global `verified` requirement yet — see Email verification below.
- Tokens expire after `SANCTUM_EXPIRATION` minutes (default 30 days); expired
  tokens are pruned daily by the `sanctum:prune-expired` schedule.
- `POST /logout-all` (below) revokes every token belonging to the account.

### `GET /user`

Returns the authenticated user as a `UserResource` **without** a `data`
wrapper. Includes `profile` (with campus/interests) and `settings` when loaded.

### `POST /logout`

Deletes the current access token only (other devices stay signed in).
`200` with `{"message":"Logout berhasil."}`.

### `POST /logout-all`

Authentication: `auth:sanctum`. Revokes **every** personal access token owned
by the authenticated account, including the token used for this request;
other users' tokens are never touched. `200` with
`{"message":"Semua sesi berhasil dicabut."}`. Errors: `401` when
unauthenticated, `429` when rate limited. After this call the client must
log in again on every device.

### Email verification

| Method | Path | Authentication | Middleware | Response |
| --- | --- | --- | --- | --- |
| POST | `/email/verification-notification` | Bearer token | `auth:sanctum`, `throttle:api` | `202` uniform message (sent or already verified) |
| GET | `/email/verify/{id}/{hash}` | Public signed link | `signed`, `throttle:10,1` | `200` verified (idempotent) |

- `POST /email/verification-notification` (route name `verification.send`):
  sends the Laravel verification notification to the authenticated user's
  email if not yet verified. The body is always
  `{"message":"Jika akun ini memerlukan verifikasi, tautan verifikasi telah dikirim."}`
  with `202`, whether or not the account was already verified (no enumeration
  signal). Errors: `401` unauthenticated, `429` rate limited. Mail delivery
  requires SMTP/`MAIL_*` configuration in production (default `log` driver
  only writes to the log).
- `GET /email/verify/{id}/{hash}` (route name `verification.verify`): the
  link in the email. The `signed` middleware validates signature and expiry
  (60 minutes by default); the controller also checks
  `hash_equals(sha1(email), hash)`. Success: `200`
  `{"message":"Email berhasil diverifikasi."}` and `email_verified_at` is set.
  Errors: `403` invalid/expired/tampered signature or hash mismatch, `404`
  user not found, `429` rate limited. Visiting an already-verified link
  again is an idempotent `200` (timestamp unchanged).
- Registration triggers the first notification automatically.
  `email_verified_at` cannot be set from any request. No endpoint currently
  requires the `verified` middleware, so unverified accounts can still use
  the API until a product decision enforces it. There is no
  change-email endpoint yet.

## Conventions

### Success envelopes

| Shape | Used by |
| --- | --- |
| Resource object directly | `GET /user`, profile endpoints, story `show` |
| `{"message": "...", "data": ...}` | Most create/update actions |
| `{"data": [...]}` + `links`/`meta` | Resource collections/paginators — likes, matches, stories, conversations, discover, campuses, interests, **notifications, communities, community posts** |
| Custom meta | `GET /conversations/{id}/messages` |
| Binary file (`200`, file body) | `GET /stories/{story}/media`, `GET /messages/{message}/media` |

Resource collections from `JsonResource::collection()` include:

```json
{
  "data": [],
  "links": { "first": "...", "last": "...", "prev": null, "next": null },
  "meta": { "current_page": 1, "from": 1, "last_page": 1, "per_page": 15, "to": 0, "total": 0 }
}
```

Notifications, communities, and community posts previously returned the raw
Laravel paginator with models serialized directly; they now return the same
`data`/`links`/`meta` resource-collection envelope as the other list
endpoints, with curated nested user shapes (`id`, `name`, `profile`) that
never include another user's `email`, `role`, or `password`.

### Errors

| Status | Meaning |
| --- | --- |
| `401` | Missing/invalid bearer token; `{"message":"Unauthenticated."}` |
| `403` | Authenticated but not allowed (policy, block, inactive account, ownership) |
| `404` | Route model not found or not a member of the resource |
| `422` | Validation failure: `{"message":"...","errors":{"field":["..."]}}` |
| `429` | Rate limit exceeded (`Retry-After` header; see below) |
| `500` | Unhandled server error; JSON rendering is enabled for `api/*` |

Messages are written in Indonesian in most controllers.

### Rate limiting

| Scope | Limit |
| --- | --- |
| `POST /login` | 5/min per email+IP; 20/min per IP (`throttle:login`) |
| `POST /register` | 5/min and 20/hour per IP (`throttle:register`) |
| Authenticated safe methods (`GET`/`HEAD`/`OPTIONS`) | 120/min per user/IP (`throttle:api`) |
| Authenticated writes (`POST`/`PUT`/`PATCH`/`DELETE`) | 60/min per user/IP (`throttle:api`) |

Responses include `X-RateLimit-Limit`/`X-RateLimit-Remaining` headers.
Browser CORS is disabled unless the origin is listed in
`CORS_ALLOWED_ORIGINS`.

### Media endpoints (authenticated downloads)

Story and chat media live on the **private** disk and are only served through
these endpoints — there is no public `/storage/...` URL for them:

| Method | Path | Authentication | Authorization | Success |
| --- | --- | --- | --- | --- |
| GET | `/stories/{story}/media` | Bearer token required | `StoryPolicy::view` (owner, or visibility `public`/`matches` with active match; blocks honored; unexpired only) | `200` binary file body |
| GET | `/messages/{message}/media` | Bearer token required | `ConversationPolicy::view` on the message's conversation (active membership; blocked direct chats denied) | `200` binary file body |

- Errors: `401` unauthenticated · `403` authenticated but not allowed ·
  `404` story/message/conversation not found, media file missing, or the
  stored path is unsafe (traversal/backslash/NUL/absolute) · `429` rate limited.
- Responses carry the file with its detected `Content-Type`,
  `Content-Disposition: inline`, and `X-Content-Type-Options: nosniff`.
- Fetch them with the bearer token attached, e.g.
  `curl -H "Authorization: Bearer <token>" /api/stories/1/media`.
  In Flutter, use the configured HTTP client / `Image.network` with headers —
  media URLs are API endpoints, not static files.
- `media_url` in `StoryResource`/`MessageResource` (including the nested
  `story` object in a message) is the absolute URL of these endpoints.
  `reply_to` carries only `media_path` (no `media_url`); use
  `GET /messages/{reply_to_id}/media` for a replied-to attachment.
- `media_path` is a storage-relative path (e.g. `stories/1/abc.jpg`). It is
  **not** a URL: never build `/storage/{media_path}` client-side. Legacy
  files still on the public disk are served through the same authorized
  endpoints until `php artisan media:migrate-private` has been run (see
  `docs/ARCHITECTURE.md`). These are operator Artisan commands, not HTTP
  routes: preview with
  `media:migrate-private --dry-run`; inventory orphans read-only with
  `media:audit-orphans`.

### Pagination parameters

- Most list endpoints: `per_page` integer `1..50`, default 15, unless stated.
- `GET /discover`: `per_page` `1..50`, default 15.
- `GET /conversations/{id}/messages`: `per_page` `1..100`, default 30, plus
  `before_id` for backwards pagination.
- Notifications, community list, and community posts are fixed at 20 per page.
- Community members are returned as a non-paginated array.

## Endpoint summary

All routes below require `auth:sanctum` unless marked public.

### Authentication and account

| Method | Path | Notes |
| --- | --- | --- |
| POST | `/register` | Public. See above. |
| POST | `/login` | Public. See above. |
| GET | `/user` | Current user. |
| POST | `/logout` | Revoke current token. |
| POST | `/logout-all` | Revoke all tokens of the account. |
| POST | `/forgot-password` | Public (`throttle:6,1`). Uniform `202` whether or not the email is registered. |
| POST | `/reset-password` | Public (`throttle:6,1`). Body `token`, `email`, `password` + `password_confirmation` (min 8). Revokes all tokens on success. |
| DELETE | `/user` | Delete own account. Body `password` (confirmed against the account). Soft-deletes and revokes all tokens; wrong password is `422`. |
| POST | `/email/verification-notification` | Authenticated. Send/resend verification link (`202`, uniform). |
| GET | `/email/verify/{id}/{hash}` | Public signed link (`signed`, `throttle:10,1`). Verify email. |
| GET | `/settings` | Current user settings. |
| PATCH | `/settings` | Update selected settings. |
| GET | `/profile` | Current user's own profile. |
| PUT/PATCH | `/profile` | Update own profile. |
| PUT | `/profile/interests` | Replace interest selection. |
| POST | `/onboarding/complete` | Validate required fields and set completion time. |
| POST | `/profile/avatar` | Upload/replace own avatar (multipart field `avatar`, image ≤ 2 MB). Stores on the private disk under `avatars/{user_id}/` and returns the profile. |
| GET | `/profile/avatar/media` | Download own avatar file (authenticated, own account only). |
| GET | `/campuses` | Active campuses. |
| GET | `/interests` | Active interests. |

#### `PATCH /settings`

All fields optional: `profile_visibility` (`public|campus|matches|private`),
`show_age`, `show_campus`, `show_online_status`, `allow_story_replies`
(booleans), `allow_messages` (`everyone|matches|nobody`), `notify_likes`,
`notify_matches`, `notify_messages`, `notify_community` (booleans),
`daily_limit_minutes` (integer ≥ 0), `quiet_hours_start` / `quiet_hours_end`
(`H:i`). Returns the raw settings model under `data`.

#### `PUT/PATCH /profile`

Optional fields: `nickname` (max 60), `age` (1–120), `gender`
(`male|female`; aliases `boy`/`girl` and Indonesian labels are normalized),
`connection_preference` (`male|female|everyone`; aliases normalized),
`campus_id` (active campus), `faculty` (max 100), `study_program` (max 100),
`enrollment_year` (1900–2100), `avatar_path` (max 512 string), `bio` (max 300),
`city` / `province` (max 100), `is_discoverable` (boolean). Returns a
`ProfileResource` directly.

`avatar_path` may also be set directly only when it matches
`avatars/{own_user_id}/{image}` (F-16); prefer `POST /profile/avatar`, which
stores an uploaded file with a server-generated name and removes the
previous own avatar file.

#### `PUT /profile/interests`

```json
{ "interests": [1, 2, 3] }
```

`interests` is required to be present and an array of distinct active interest
IDs. Replaces the whole selection. Returns the profile.

#### `POST /onboarding/complete`

No body. Requires `nickname`, `age`, `gender`, `campus_id`, `faculty`,
`study_program`, `enrollment_year`, and at least two interests. Missing fields
produce `422` keyed by field; `profile_completed_at` is set once.

### Discovery

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/discover` | Paginated discoverable profiles. |

Returns `PublicProfileResource` pages. The query excludes the viewer, inactive
or deleted users, blocked users (both directions), passed users, profiles
without `profile_completed_at`, and profiles whose `profile_visibility`
does not allow the viewer — filtering happens in the database query (so
`meta.total` only counts visible profiles), and `show_age`/`show_campus`
are applied by the resource. Visibility rules at query level:

- `public`: shown.
- `campus` (also the default when no settings row exists): shown only for
  the same campus when both campus ids are known; when **both** are null it
  falls back to visible (compatibility behavior shared with
  `PublicProfileResource`); if exactly one side has a campus, hidden.
- `matches`: shown only with an **active** mutual match (inactive/unmatched
  matches do not count). Already-matched users are otherwise excluded from
  discovery except under this `matches` branch.
- `private`: never shown.

`per_page` max 50. Profile objects in API responses that represent other users may include `profile_hidden: true` with many fields set to `null`/empty when the viewer is not allowed to view that profile under privacy rules; clients must handle nullable fields (and `show_age`/`show_campus` effects).

### Likes, passes, matches

| Method | Path | Notes |
| --- | --- | --- |
| POST | `/likes` | Like a user; may create a match. |
| GET | `/likes/sent` | Paginated likes sent by the viewer. |
| GET | `/likes/received` | Paginated likes received, with `liked_back`. |
| POST | `/passes` | Pass on a user. |
| GET | `/matches` | Active matches. |
| DELETE | `/matches/{match}` | Unmatch; member-only. |

`POST /likes` and `POST /passes` require `user_id` (active, non-self, existing).
Blocked pairs get `403`. A like returns `201` when newly created, `200` when it
already existed; a mutual like returns `matched: true` and a `match` object.
`POST /passes` is idempotent (`201` new, `200` existing).

`DELETE /matches/{match}` checks that the authenticated user is one of the two
members (`403` otherwise), withdraws both likes, and marks the match
`unmatched`. Re-liking can reactivate the same row.

### Favorites and blocks

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/favorites` | Paginated favorites, blocked users filtered out. |
| POST | `/favorites` | Add favorite (`user_id`). Idempotent: `201`/`200`. |
| DELETE | `/favorites/{user}` | Remove only the viewer's favorite row. |
| GET | `/blocked-users` | Paginated blocks created by the viewer. |
| POST | `/blocked-users` | Block (`user_id`, optional `reason` max 255). |
| DELETE | `/blocked-users/{user}` | Remove the viewer's block. |

Blocking withdraws likes and deactivates any active match between the pair.

### Conversations and messages

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/conversations` | Paginated conversations with active membership. |
| POST | `/conversations/direct` | Open/reuse the canonical direct chat. |
| POST | `/conversations/group` | Create a group owned by the viewer. |
| GET | `/conversations/{conversation}` | Member-only conversation detail. |
| GET | `/conversations/{conversation}/messages` | Paginated messages. |
| POST | `/conversations/{conversation}/messages` | Send text/image/story reply. |
| POST | `/conversations/{conversation}/read` | Update read cursor. |
| POST | `/conversations/{conversation}/members` | Add group members (admin/owner). |
| PATCH | `/conversations/{conversation}/members/{userId}` | Change role (owner). |
| DELETE | `/conversations/{conversation}/members/{userId}` | Remove member or leave. |
| DELETE | `/messages/{message}` | Soft delete a message. |
| GET | `/messages/{message}/media` | Download chat attachment (authenticated). |

#### Direct and group creation

- `POST /conversations/direct`: `user_id` required (active, non-self, existing).
  Applies the target's `allow_messages` setting (`nobody` → `403`, `matches`
  without an active match → `403`) and block rules. Returns `201` if a new
  conversation was created, `200` if it already existed.
- `POST /conversations/group`: `name` required max 120; `member_ids` optional
  array max 100 of distinct active users, excluding the creator. The creator
  becomes owner. Returns `201`. If any initial member is blocked with the
  creator or with another initial member (either direction), creation fails
  with `403` and no conversation is created.

#### Messages

`GET /conversations/{id}/messages?per_page=30&before_id=123` returns the newest
page in ascending display order:

```json
{
  "data": [ /* MessageResource */ ],
  "meta": { "per_page": 30, "has_more": true, "next_before_id": 94 }
}
```

`POST /conversations/{id}/messages` fields:

| Field | Rules |
| --- | --- |
| `type` | required: `text`, `image`, `story_reply` |
| `body` | nullable string max 5000; required for `text` and `story_reply` |
| `image` | file, required for `image`; jpg/jpeg/png/webp/gif; max 10 MB |
| `story_id` | required for `story_reply`; must belong to the other direct participant, be visible, and allow replies |
| `reply_to_id` | optional; must belong to the same conversation (checked in the service) |

`system` messages are application-generated only. Story replies are allowed
only in direct conversations. Returns `201` with the `MessageResource`.

`POST /conversations/{id}/read` accepts optional `last_read_message_id` (must
belong to the conversation; defaults to the latest message).

#### Membership

- `POST .../members`: `user_ids` required array 1–50, active, non-self,
  distinct. Admin/owner only. A candidate blocked (either direction) with the
  actor, an active member, or another candidate in the same request is
  rejected with `403`. Members who were already in the group before a block
  existed are not removed automatically.
- `PATCH .../members/{userId}`: `role` in `member,admin,owner`. Owner only;
  `owner` transfers ownership and demotes the previous owner to admin.
- `DELETE .../members/{userId}`: self means leave (owner cannot leave until
  transferring ownership); removing somebody else requires admin/owner with
  role hierarchy enforced in `ChatService::removeMember`.
- `DELETE /messages/{message}`: sender, or group admin/owner. Soft deletes and
  repairs the conversation's last-message pointer.

`ConversationResource` includes `display_name`, `other_user`, loaded `members`,
viewer `role`, read cursor, `unread_count`, `last_message`, and timestamps.

### Stories

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/stories/feed` | Paginated visible stories. |
| POST | `/stories` | Upload a story (multipart). |
| GET | `/stories/{story}` | Single visible story. |
| POST | `/stories/{story}/views` | Record a unique view. |
| GET | `/stories/{story}/views` | Owner-only viewers list (public profiles, paginated). |
| POST | `/stories/{story}/likes` | Like (idempotent; owner self-like `403`). |
| DELETE | `/stories/{story}/likes` | Unlike (idempotent). |
| DELETE | `/stories/{story}` | Owner-only soft delete. |
| GET | `/stories/{story}/media` | Download story media (authenticated). |

`POST /stories` multipart fields:

| Field | Rules |
| --- | --- |
| `media` | required file; JPEG/PNG/WebP/GIF/MP4/QuickTime/WebM; max 50 MB |
| `caption` | optional string max 255 |
| `duration_seconds` | optional integer 1–60 (default 5) |
| `visibility` | optional `public`, `matches`, `private` (default `public`) |

Stories expire 24 hours after creation. Feed/show/view/like require the story
to be unexpired and visible under block and visibility rules. Own stories are
visible to the owner, but the owner **cannot like their own story**
(`POST /stories/{story}/likes` → `403`, no like record created); other users
like idempotently (`201` new, `200` duplicate). `views_count`, `likes_count`, `is_viewed`, and `is_liked`
are added by the service. Uploads are stored on the **private** disk;
`media_url` points to `GET /stories/{story}/media` (see Media endpoints).
`media_path` is a storage-relative path, not a public URL. Media is deleted
by the daily cleanup command after expiry (and after soft delete if the story
is already trashed).

### Notifications

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/notifications` | Resource paginator (`data`/`links`/`meta`), newest first, actor loaded, 20/page. |
| GET | `/notifications/unread-count` | `{"unread_count": n}` |
| POST | `/notifications/read-all` | Mark all viewer notifications read. |
| POST | `/notifications/{notification}/read` | Mark one read; ownership checked. |
| DELETE | `/notifications/{notification}` | Delete one; ownership checked. |

Notification records contain `type`, `title`, `body`, `data` (array), `actor_id`,
`read_at`, and timestamps. The nested `actor` is curated to
`{id, name, profile}` (`NotificationResource`); it never contains the actor's
`email` or other account fields.

### Communities

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/communities` | Resource paginator; public + active private memberships, 20/page. |
| POST | `/communities` | Create community + group conversation. |
| GET | `/communities/{community}` | View; private requires active membership. |
| PATCH | `/communities/{community}` | Admin/owner/moderator. |
| DELETE | `/communities/{community}` | Owner/admin (soft delete). |
| GET | `/communities/{community}/members` | Non-paginated mapped member rows with curated public profiles. |
| POST | `/communities/{community}/join` | Join public or request private. |
| DELETE | `/communities/{community}/leave` | Active member; owner must transfer first. |
| POST | `/communities/{community}/transfer-owner` | `user_id` of an active member. |
| PATCH | `/communities/{community}/members/{userId}` | `role` in `member,moderator,admin,owner`. |
| POST | `/communities/{community}/members/{userId}/approve` | Approve pending join request (manager roles). |
| POST | `/communities/{community}/members/{userId}/reject` | Reject pending join request (manager roles). |
| POST | `/communities/{community}/members/{userId}/ban` | Role hierarchy enforced (see below). |
| POST | `/communities/{community}/members/{userId}/unban` | Role hierarchy enforced (see below). |

`POST /communities` fields: `name` required max 120, `username` required max 60,
`category` required max 60, `slug` optional max 140, `description` optional,
`privacy` optional `public|private`. Slugs/usernames are made unique
automatically. A group conversation is created and the owner is synced into it.

Join behavior: public → `active` and added to conversation; private → `pending`;
banned → `403`; already active/pending → `200` with a status message
(duplicate join requests are idempotent). Leaving sets `left`; the owner must
transfer ownership first. If the joining user is blocked (either direction)
with an active member of the community conversation, the community
membership is created but the user is **not** synced into the conversation.

Approval flow: `POST .../members/{userId}/approve` and `.../reject` require
an active moderator/admin/owner (`manageMembers`; hierarchy enforced in
`CommunityService`). Approve sets the pending membership to `active`
(`joined_at` = approval time) and syncs the user into the community
conversation (subject to the block rule above); reject sets it to `left`
(the user may request again). Pending members cannot view a private
community, its posts, or its conversation. Both endpoints return `404` when
no pending request exists for that user, `403` for unauthorized actors, and
`200` with `{"message":"Permintaan bergabung disetujui."}` /
`{"message":"Permintaan bergabung ditolak."}` on success.

Moderation hierarchy (`owner > admin > moderator > member`, enforced in
`CommunityService`): nobody can ban themselves (`422`), the community owner
can never be banned (`403`), and an actor can only ban/unban members ranked
strictly below them (`403` otherwise) — e.g. a moderator can ban a plain
member but not an admin, the owner, or themselves. `PATCH .../members/{userId}`
likewise cannot rewrite the current owner's role or the actor's own role;
ownership changes only via `transfer-owner`.

### Community posts and reactions

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/communities/{community}/posts` | Resource paginator, pinned first, 20/page. |
| POST | `/communities/{community}/posts` | Active member only. |
| PATCH | `/community-posts/{post}` | Author or moderator/admin/owner. |
| DELETE | `/community-posts/{post}` | Author or moderator/admin/owner (soft delete). |
| POST | `/community-posts/{post}/reactions` | Active member; `reaction` string max 20. |
| DELETE | `/community-posts/{post}/reactions` | Remove own reaction. |

Post create fields: `title` required max 180, `body` required string,
`category` optional max 60. Authorship is always taken from the authenticated
user (`author()->associate(...)`); `author_id` is not mass-assignable and a
client-supplied `author_id` is ignored, so posts cannot be forged in another
member's name. The nested `author` in responses is curated to
`{id, name, profile}` (`CommunityPostResource`).

## Route count

`php artisan route:list` reports **79 routes under `api/`**: the original
73 plus `POST /forgot-password`, `POST /reset-password`, `DELETE /user`,
`POST /profile/avatar`, `GET /profile/avatar/media` (named
`avatar.media`), and `GET /stories/{story}/views`. The remaining route rows
are the welcome
page, Laravel Boost browser logs (dev tool), Sanctum CSRF cookie, the
storage file routes, and `/up`.
