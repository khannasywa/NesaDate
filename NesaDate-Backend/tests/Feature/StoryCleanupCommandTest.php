<?php

namespace Tests\Feature;

use App\Models\Story;
use App\Models\User;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class StoryCleanupCommandTest extends TestCase
{
    use RefreshDatabase;

    public function test_command_soft_deletes_expired_story_and_deletes_its_media(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $expiredPath = 'stories/'.$user->id.'/expired.jpg';
        $activePath = 'stories/'.$user->id.'/active.jpg';

        Storage::disk('public')->put($expiredPath, 'expired-media');
        Storage::disk('public')->put($activePath, 'active-media');

        $expired = $this->makeStory($user, [
            'media_path' => $expiredPath,
            'expires_at' => now()->subMinute(),
        ]);

        $active = $this->makeStory($user, [
            'media_path' => $activePath,
            'expires_at' => now()->addHours(12),
        ]);

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('1 stories deleted')
            ->expectsOutputToContain('1 media files deleted')
            ->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $expired->id]);
        Storage::disk('public')->assertMissing($expiredPath);

        $this->assertNotSoftDeleted('stories', ['id' => $active->id]);
        Storage::disk('public')->assertExists($activePath);
    }

    public function test_command_handles_missing_media_files_without_failing(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $story = $this->makeStory($user, [
            'media_path' => 'stories/'.$user->id.'/already-gone.jpg',
            'expires_at' => now()->subHour(),
        ]);

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('0 media files deleted')
            ->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $story->id]);
        Storage::disk('public')->assertMissing($story->media_path);
    }

    public function test_command_does_not_delete_media_that_is_still_referenced_by_another_story(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $sharedPath = 'stories/'.$user->id.'/shared.jpg';

        Storage::disk('public')->put($sharedPath, 'shared-media');

        $expired = $this->makeStory($user, [
            'media_path' => $sharedPath,
            'expires_at' => now()->subMinute(),
        ]);

        $stillActive = $this->makeStory($user, [
            'media_path' => $sharedPath,
            'expires_at' => now()->addHours(12),
        ]);

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('1 media files retained')
            ->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $expired->id]);
        $this->assertNotSoftDeleted('stories', ['id' => $stillActive->id]);
        Storage::disk('public')->assertExists($sharedPath);
    }

    public function test_command_deletes_shared_media_once_all_referencing_stories_are_trashed(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $sharedPath = 'stories/'.$user->id.'/shared-expired.jpg';

        Storage::disk('public')->put($sharedPath, 'shared-media');

        $first = $this->makeStory($user, [
            'media_path' => $sharedPath,
            'expires_at' => now()->subMinutes(2),
        ]);

        $second = $this->makeStory($user, [
            'media_path' => $sharedPath,
            'expires_at' => now()->subMinute(),
        ]);

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('2 stories deleted')
            ->expectsOutputToContain('1 media files deleted')
            ->expectsOutputToContain('1 media files retained')
            ->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $first->id]);
        $this->assertSoftDeleted('stories', ['id' => $second->id]);
        Storage::disk('public')->assertMissing($sharedPath);
    }

    public function test_command_cleans_media_of_already_soft_deleted_expired_story(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $path = 'stories/'.$user->id.'/user-deleted.jpg';

        Storage::disk('public')->put($path, 'media');

        $story = $this->makeStory($user, [
            'media_path' => $path,
            'expires_at' => now()->subMinute(),
        ]);

        $story->delete();

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('0 stories deleted')
            ->expectsOutputToContain('1 media files deleted')
            ->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $story->id]);
        Storage::disk('public')->assertMissing($path);
    }

    public function test_command_is_idempotent(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $path = 'stories/'.$user->id.'/idempotent.jpg';

        Storage::disk('public')->put($path, 'media');

        $story = $this->makeStory($user, [
            'media_path' => $path,
            'expires_at' => now()->subMinute(),
        ]);

        $this->artisan('stories:cleanup')->assertSuccessful();

        $deletedAt = Story::withTrashed()->findOrFail($story->id)->deleted_at?->toIso8601String();

        $this->artisan('stories:cleanup')
            ->expectsOutputToContain('0 stories deleted')
            ->expectsOutputToContain('0 media files deleted')
            ->assertSuccessful();

        $this->assertSame(1, Story::withTrashed()->whereKey($story->id)->count());
        $this->assertSame(
            $deletedAt,
            Story::withTrashed()->findOrFail($story->id)->deleted_at?->toIso8601String(),
        );
        Storage::disk('public')->assertMissing($path);
    }

    public function test_command_never_deletes_files_outside_the_story_directory(): void
    {
        Storage::fake('public');

        $user = $this->makeUser();
        $path = 'avatars/'.$user->id.'/profile.jpg';

        Storage::disk('public')->put($path, 'not-a-story-file');

        $story = $this->makeStory($user, [
            'media_path' => $path,
            'expires_at' => now()->subMinute(),
        ]);

        $this->artisan('stories:cleanup')->assertSuccessful();

        $this->assertSoftDeleted('stories', ['id' => $story->id]);
        Storage::disk('public')->assertExists($path);
    }

    public function test_story_cleanup_is_scheduled_daily_and_without_overlapping(): void
    {
        $this->artisan('schedule:list')->assertSuccessful();

        $event = collect($this->app->make(Schedule::class)->events())
            ->first(fn (Event $event): bool => str_contains((string) $event->command, 'stories:cleanup'));

        $this->assertNotNull($event, 'The stories:cleanup command is not scheduled.');
        $this->assertSame('0 0 * * *', $event->expression);
        $this->assertTrue($event->withoutOverlapping);
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();

        $user->profile()->create([
            'nickname' => 'User '.$user->id,
        ]);

        return $user;
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function makeStory(User $user, array $attributes = []): Story
    {
        $story = new Story(array_merge([
            'user_id' => $user->id,
            'media_path' => 'stories/'.$user->id.'/'.uniqid('story_', true).'.jpg',
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ], $attributes));

        if ($story->expires_at !== null && $story->expires_at->isPast()) {
            $story->created_at = $story->expires_at->copy()->subHour();
            $story->updated_at = $story->created_at;
        }

        $story->save();

        return $story;
    }
}
