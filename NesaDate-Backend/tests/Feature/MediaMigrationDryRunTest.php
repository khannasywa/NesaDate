<?php

namespace Tests\Feature;

use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MediaMigrationDryRunTest extends TestCase
{
    use RefreshDatabase;

    public function test_dry_run_does_not_copy_or_delete_and_does_not_change_db_state(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/dry.jpg';
        Storage::disk('public')->put($path, 'legacy-bytes');

        Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);

        $this->artisan('media:migrate-private --dry-run')->assertSuccessful();

        Storage::disk('public')->assertExists($path);
        Storage::disk('private')->assertMissing($path);
        $this->assertDatabaseHas('stories', ['media_path' => $path]);
    }

    public function test_dry_run_classifies_missing_unsafe_existing_and_conflicting_targets_without_changes(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $base = 'stories/'.$owner->id;

        $wouldMigrate = $base.'/would.jpg';
        Storage::disk('public')->put($wouldMigrate, 'legacy');
        $missing = $base.'/missing.jpg';
        $alreadySameSize = $base.'/already.jpg';
        Storage::disk('public')->put($alreadySameSize, 'same-bytes');
        Storage::disk('private')->put($alreadySameSize, 'same-bytes');
        $alreadyPrivateOnly = $base.'/private-only.jpg';
        Storage::disk('private')->put($alreadyPrivateOnly, 'priv');
        $conflict = $base.'/conflict.jpg';
        Storage::disk('public')->put($conflict, 'long-public-bytes');
        Storage::disk('private')->put($conflict, 'x');

        foreach ([$wouldMigrate, $missing, $alreadySameSize, $alreadyPrivateOnly, $conflict] as $path) {
            $this->makeStory($owner, $path);
        }
        $unsafe = $this->makeStory($owner, $base.'/unsafe-placeholder.jpg');
        $unsafe->forceFill(['media_path' => '../evil.jpg'])->save();

        $dbBefore = Story::withTrashed()->orderBy('id')->pluck('media_path')->all();

        $this->artisan('media:migrate-private --dry-run')
            ->assertExitCode(1)
            ->expectsOutputToContain('1 would migrate (public->private)')
            ->expectsOutputToContain('1 already in private (identical checksum)')
            ->expectsOutputToContain('1 already in private only')
            ->expectsOutputToContain('1 destination conflicts (checksum mismatch)')
            ->expectsOutputToContain('1 missing on public')
            ->expectsOutputToContain('1 unsafe paths rejected');

        // Filesystem unchanged.
        Storage::disk('public')->assertExists($wouldMigrate);
        Storage::disk('private')->assertMissing($wouldMigrate);
        Storage::disk('public')->assertExists($conflict);
        $this->assertSame('x', Storage::disk('private')->get($conflict));

        // Database unchanged.
        $this->assertSame($dbBefore, Story::withTrashed()->orderBy('id')->pluck('media_path')->all());
    }

    public function test_dry_run_counts_shared_media_once(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/shared.jpg';
        Storage::disk('public')->put($path, 'legacy');

        $this->makeStory($owner, $path);
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private --dry-run')
            ->assertSuccessful()
            ->expectsOutputToContain('1 would migrate (public->private)');

        Storage::disk('public')->assertExists($path);
        Storage::disk('private')->assertMissing($path);
    }

    public function test_normal_migration_fails_on_existing_private_checksum_conflict_and_keeps_public_file(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/conflict.jpg';
        Storage::disk('public')->put($path, 'legacy-bytes-long');
        Storage::disk('private')->put($path, 'x');
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private')
            ->assertExitCode(1)
            ->expectsOutputToContain('Conflict (checksum mismatch)');

        Storage::disk('public')->assertExists($path);
        $this->assertSame('x', Storage::disk('private')->get($path));
    }

    public function test_normal_migration_same_size_different_content_is_conflict_and_keeps_both_files(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/already.jpg';
        Storage::disk('public')->put($path, 'abcd');
        Storage::disk('private')->put($path, 'wxyz');
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private')
            ->assertExitCode(1)
            ->expectsOutputToContain('1 conflicts kept');

        // Neither side is overwritten or deleted on conflict.
        $this->assertSame('wxyz', Storage::disk('private')->get($path));
        $this->assertSame('abcd', Storage::disk('public')->get($path));
    }

    public function test_dry_run_same_size_different_content_is_conflict_without_changes(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/same-size.jpg';
        Storage::disk('public')->put($path, 'abcd');
        Storage::disk('private')->put($path, 'wxyz');
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private --dry-run')
            ->assertExitCode(1)
            ->expectsOutputToContain('1 destination conflicts (checksum mismatch)');

        $this->assertSame('abcd', Storage::disk('public')->get($path));
        $this->assertSame('wxyz', Storage::disk('private')->get($path));
    }

    public function test_normal_migration_destination_only_is_already_present(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/private-only.jpg';
        Storage::disk('private')->put($path, 'priv');
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private')
            ->assertSuccessful()
            ->expectsOutputToContain('1 already in private only');

        $this->assertSame('priv', Storage::disk('private')->get($path));
        Storage::disk('public')->assertMissing($path);
    }

    public function test_copy_failure_keeps_source_file(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/blocked.jpg';
        Storage::disk('public')->put($path, 'legacy-bytes');
        // A directory at the destination path makes the copy fail.
        Storage::disk('private')->makeDirectory($path);
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private')->assertExitCode(1);

        $this->assertSame('legacy-bytes', Storage::disk('public')->get($path));
    }

    public function test_migration_is_idempotent_on_rerun(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/idem.jpg';
        Storage::disk('public')->put($path, 'idem-bytes');
        $this->makeStory($owner, $path);

        $this->artisan('media:migrate-private')->assertSuccessful();
        $this->assertSame('idem-bytes', Storage::disk('private')->get($path));
        Storage::disk('public')->assertMissing($path);

        // Second run: source is gone, destination already present; nothing changes.
        $this->artisan('media:migrate-private')
            ->assertSuccessful()
            ->expectsOutputToContain('1 already in private only');
        $this->assertSame('idem-bytes', Storage::disk('private')->get($path));
    }

    private function makeStory(User $owner, string $path): Story
    {
        return Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create(['nickname' => 'User '.$user->id]);

        return $user;
    }
}
