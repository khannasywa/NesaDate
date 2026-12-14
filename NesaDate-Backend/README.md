# NesaDate Backend

JSON API for NesaDate, a campus-oriented social and dating application. The
backend is a Laravel application that exposes token-authenticated endpoints for
onboarding, discovery, likes and matches, direct/group chat, stories,
notifications, and communities.

The Flutter client lives in the sibling directory `../NesaDate-Frontend`. Its
Phase 6A foundation (Dio client, secure token storage, real
register/login/session-restore/logout and email-verification resend) is wired
to this API; feature screens (discover, chat, stories, notifications,
communities, server profile) are not integrated yet. See
[`docs/FLUTTER_API_COMPATIBILITY.md`](docs/FLUTTER_API_COMPATIBILITY.md).

## Stack

| Component | Version / choice |
| --- | --- |
| PHP | `^8.3` (verified with PHP 8.3.6) |
| Framework | Laravel Framework 13.46.0 (`laravel/framework` `^13.17`) |
| Authentication | Laravel Sanctum 4 bearer tokens |
| Database | MySQL 8 for local development; SQLite in-memory for tests |
| File storage | Private disk for story/chat media (`storage/app/private`, served via authenticated endpoints); `public` disk only for genuinely public assets |
| Tests | PHPUnit 12 via `php artisan test` |
| Formatter | Laravel Pint |

The `composer.lock` file is the source of truth for installed versions; the
`composer.json` constraint is a minimum, not the installed version.

## Requirements

- PHP 8.3 or newer with `openssl`, `pdo`, `mbstring`, `tokenizer`, `xml`,
  `ctype`, `json`, `fileinfo`, and `pdo_mysql` (or `pdo_sqlite` for SQLite).
- Composer 2.
- MySQL 8 / MariaDB 10.6+ if you use the checked-in local configuration, or
  SQLite for a quick start.
- A writable `storage/` and `bootstrap/cache/` directory.

## Installation

```bash
composer install
cp .env.example .env          # Windows: copy .env.example .env
php artisan key:generate
```

Configure the database in `.env`. The repository's current local `.env` uses
MySQL:

```dotenv
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=nesadate_db
DB_USERNAME=nesadate
DB_PASSWORD=...
```

For a quick SQLite setup instead:

```dotenv
DB_CONNECTION=sqlite
# DB_DATABASE can be omitted to use database/database.sqlite
```

Then create the schema and reference data:

```bash
php artisan migrate --seed
php artisan storage:link
```

`DatabaseSeeder` loads `CampusSeeder` and `InterestSeeder`; there is no demo
user seeder. Register through `POST /api/register` to create a user.

Start the development server:

```bash
php artisan serve
```

The API base URL is then `http://127.0.0.1:8000/api`. The health endpoint is
`GET /up`.

### Windows note

If your default `php` on Windows is older than 8.3, run the commands from WSL or
point the shell at a PHP 8.3+ binary. The tests and `vendor/` dependencies
require PHP 8.3+.

## Environment

Important variables (see `.env.example` for the full template):

| Variable | Purpose |
| --- | --- |
| `APP_KEY` | Encryption key; generate with `php artisan key:generate`. |
| `APP_DEBUG` | Must be `false` in production. |
| `APP_URL` | Base URL used to build absolute API/media endpoint URLs. Story/chat `media_url` values point at authenticated API endpoints, not `/storage/...`. |
| `DB_*` | Database connection. |
| `FILESYSTEM_DISK` | Default disk; story/chat uploads explicitly use the `private` disk. |
| `SANCTUM_EXPIRATION` | Bearer-token lifetime in minutes (default `43200`, 30 days). |
| `CORS_ALLOWED_ORIGINS` | Comma-separated browser origins; empty disables browser CORS. |
| `SANCTUM_TOKEN_PREFIX` | Optional token prefix for secret scanning. |
| `SESSION_DRIVER` | Web-session storage; API requests use bearer tokens. |
| `MAIL_*` | Mail transport for email-verification links; production needs real SMTP (default `log` does not deliver). |

Never commit a populated `.env`. It is listed in `.gitignore`, but the file on a
developer machine still contains real credentials — treat it as a secret.

## Rate limiting and security headers

Application-level throttling is configured in
`app/Providers/AppServiceProvider.php` and applied in `routes/api.php`:

- `POST /api/login`: 5 attempts per minute per email+IP and 20 per minute per IP;
- `POST /api/register`: 5 requests per minute and 20 per hour per IP;
- authenticated reads: 120 requests per minute per user (or IP);
- authenticated writes: 60 requests per minute per user (or IP).

Exceeding a limit returns HTTP `429` with `Retry-After`. The counters use the
configured cache store, so a shared cache (for example Redis) is required for
consistent limits across multiple application servers.

`app/Http/Middleware/SecurityHeaders.php` adds `X-Content-Type-Options`,
`X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`, and
`X-Permitted-Cross-Domain-Policies` to every response. HSTS is added only when
the request is already HTTPS. TLS termination, HTTP-to-HTTPS redirects, and any
web Content-Security-Policy remain the reverse proxy's responsibility.

Browser CORS is disabled by default: `config/cors.php` reads an explicit
comma-separated allowlist from `CORS_ALLOWED_ORIGINS` and never accepts `*`.
The Flutter mobile client does not use CORS.

Sanctum tokens expire after `SANCTUM_EXPIRATION` minutes,
`sanctum:prune-expired` is scheduled daily at 01:00, and
`POST /api/logout-all` revokes every token of the authenticated account
(`POST /api/logout` revokes only the current device's token). Login failures
(unknown email, wrong password, inactive account) return one uniform `422`
body. Registration sends an email-verification link (signed, 60-minute
expiry; resend via `POST /api/email/verification-notification`) — production
requires real SMTP (`MAIL_*`); verification is not yet enforced API-wide.
Private communities support pending join requests with
approve/reject endpoints for moderators/admins/owner.

Story and chat media is stored on the private disk and served only through
authenticated endpoints (`GET /api/stories/{story}/media`,
`GET /api/messages/{message}/media`) with the bearer token attached.
`media_path` values are storage-relative paths — clients must never build
`/storage/{media_path}` URLs from them. Legacy files still on the public disk
are served through those endpoints via a fallback until an operator runs the
one-off migration below (all commands are manual, never scheduled):

```bash
php artisan media:audit-orphans                                  # read-only inventory (counts only)
php artisan media:audit-orphans --show-paths --limit=20          # + relative paths, capped per category
php artisan media:migrate-private --dry-run                      # preview: copies/deletes nothing, no DB changes
php artisan media:migrate-private                                # real migration (backup first!)
```

- `media:audit-orphans` is read-only: it classifies managed media as
  active-referenced, trashed-only-referenced, orphan (private/public),
  legacy-public referenced, missing, or unsafe, without moving or deleting
  anything. `--show-paths` additionally lists relative paths (never
  absolute filesystem paths), capped by `--limit` per category.
- `--dry-run` reports what would migrate, what is already identical in
  private, conflicts, missing files, and unsafe paths — without touching
  the filesystem or database.
- The real migration copies only DB-referenced `stories/` and
  `chat/messages/` files, verifies each copy with a **SHA-256 checksum**,
  and only then deletes the public copy. A destination with different
  content (same or different size) is a **conflict**: it is never
  overwritten and the source is kept. Unreferenced files are never touched.
  Take a backup and review the dry run before running it for real.

## Stories and scheduled cleanup

Stories expire 24 hours after creation (`StoryService::store`). Expired stories
are soft deleted by the `stories:cleanup` command:

```bash
php artisan stories:cleanup
```

The command:

- selects expired rows including already soft-deleted rows;
- soft deletes rows that are not trashed yet;
- deletes media only under `stories/` (private disk first, legacy public
  disk as fallback), never paths outside that directory;
- skips paths containing `\`, `..`, or NUL bytes, and paths outside `stories/`;
- keeps a file that is still referenced by another **non-trashed** story row
  (trashed rows are already deleted and do not block cleanup);
- tolerates missing files and is idempotent;
- logs story and media-deletion failures and exits non-zero if any operation
  failed.

It is scheduled once per day at 00:00 with overlap protection in
`routes/console.php`, next to the daily `sanctum:prune-expired` schedule:

```php
Schedule::command('stories:cleanup')
    ->daily()
    ->withoutOverlapping();

Schedule::command('sanctum:prune-expired --hours=24')
    ->dailyAt('01:00')
    ->withoutOverlapping();
```

For the scheduler to run, add the standard Laravel cron entry on the server:

```cron
* * * * * cd /path/to/NesaDate-Backend && php artisan schedule:run >> /dev/null 2>&1
```

During local development you can run `php artisan schedule:work` instead.

## Testing

`phpunit.xml` forces SQLite `:memory:`, array cache/session, and sync queue, so
the test suite does not touch the local MySQL database.

```bash
php artisan test
php artisan test tests/Feature/StoryCleanupCommandTest.php
php artisan test tests/Feature/SecurityHardeningTest.php
```

The story cleanup suite contains eight tests covering expiry, media deletion,
missing files, shared files, already-trashed rows, idempotency, unsafe paths,
and the daily non-overlapping schedule.

The security hardening suite contains seven tests covering login/register
throttling, read/write limits, security headers, CORS, token expiry, and the
`sanctum:prune-expired` schedule.

The private-media suite (`tests/Feature/PrivateMediaTest.php`, 12 tests)
covers authorized media downloads, story visibility on media, legacy
fallback, public-to-private migration, and cleanup of private media. The
security remediation suite (`tests/Feature/SecurityRemediationTest.php`,
20 tests) covers resource payloads (no other-user email), revoke-all tokens,
community role hierarchy, group block enforcement, and post authorship.
Phase-3 suites cover Discover privacy (`DiscoverPrivacyTest`), community
approval (`CommunityApprovalTest`), email verification and uniform login
failures (`EmailVerificationTest`), story self-like rejection
(`StorySelfLikeTest`), and production-safety configuration
(`ProductionSafetyTest`). Phase-5 media-safety suites cover the read-only
orphan inventory (`MediaAuditOrphansTest`, 2 tests) and migration dry-run
(`MediaMigrationDryRunTest`, 1 test, fake disks only).

## Formatting

```bash
vendor/bin/pint app/Console/Commands/CleanupExpiredStoriesCommand.php \
    routes/console.php tests/Feature/StoryCleanupCommandTest.php
```

## Project layout

```
app/
  Console/Commands/      Artisan commands (story cleanup, private-media migration)
  Http/Controllers/      API controllers, grouped by domain
  Http/Middleware/       Security headers middleware
  Http/Requests/         Form request validation
  Http/Resources/        JSON response transformers
  Models/                Eloquent models
  Policies/              Conversation, community, story authorization
  Services/              Matching, chat, community, story, notification logic
bootstrap/app.php        Routing, middleware and exception configuration
config/                  Framework and application configuration
database/migrations/     Schema (users, discovery, chat, stories, communities)
database/seeders/        Campus and interest reference data
routes/api.php           All API routes (73 endpoints)
routes/console.php       Scheduler and Artisan closures
tests/Feature/           Endpoint and command tests
docs/                    API, architecture, security and client documentation
```

## Documentation

- [`docs/API.md`](docs/API.md) — endpoint reference, auth, payloads, errors.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — request flow, services,
  policies, data model, storage and scheduling.
- [`docs/SECURITY_AUDIT.md`](docs/SECURITY_AUDIT.md) — audit scope, findings,
  risk ratings, and open items.
- [`docs/FLUTTER_API_COMPATIBILITY.md`](docs/FLUTTER_API_COMPATIBILITY.md) —
  frontend/backend compatibility audit and integration gaps.

## Known operational limitations

Chat/story media now lives on the private disk behind authenticated
endpoints, and `POST /api/logout-all` revokes all tokens — but legacy media
still needs the one-off `media:migrate-private` run on real storage
(`--dry-run` previews it; `media:audit-orphans` only inventories orphans and
does not delete them), email
verification is available but not yet enforced API-wide (and needs
production SMTP), and production still requires `APP_DEBUG=false` with
rotated local credentials. These and other items are documented with
evidence and recommendations in the security audit. They are not hidden by
this README and have not been silently changed.
