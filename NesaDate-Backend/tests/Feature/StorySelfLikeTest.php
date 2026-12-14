<?php

namespace Tests\Feature;

use App\Models\Notification;
use App\Models\Story;
use App\Models\User;
use App\Services\MatchingService;
use App\Services\StoryService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Tests\TestCase;

class StorySelfLikeTest extends TestCase
{
    use RefreshDatabase;

    public function test_owner_cannot_like_own_story(): void
    {
        $owner = $this->makeUser();
        $story = $this->makeStory($owner);

        $this->actingAsToken($owner)->postJson('/api/stories/'.$story->id.'/likes')->assertForbidden();

        $this->assertDatabaseMissing('story_likes', ['story_id' => $story->id, 'user_id' => $owner->id]);
        $this->assertSame(0, $story->fresh()->likes()->count());
        $this->assertSame(0, Notification::query()->count());
    }

    public function test_other_user_can_like_and_duplicate_like_is_idempotent(): void
    {
        $owner = $this->makeUser();
        $fan = $this->makeUser();
        $story = $this->makeStory($owner);

        $this->actingAsToken($fan)->postJson('/api/stories/'.$story->id.'/likes')
            ->assertCreated()
            ->assertJsonPath('likes_count', 1);

        $this->actingAsToken($fan)->postJson('/api/stories/'.$story->id.'/likes')
            ->assertOk()
            ->assertJsonPath('likes_count', 1);

        $this->assertSame(1, $story->fresh()->likes()->count());
    }

    public function test_user_without_access_cannot_like_private_story(): void
    {
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $story = $this->makeStory($owner, visibility: 'private');

        $this->actingAsToken($stranger)->postJson('/api/stories/'.$story->id.'/likes')->assertForbidden();

        $this->assertDatabaseMissing('story_likes', ['story_id' => $story->id, 'user_id' => $stranger->id]);
    }

    public function test_expired_and_deleted_stories_cannot_be_liked(): void
    {
        $owner = $this->makeUser();
        $fan = $this->makeUser();
        $expired = $this->makeStory($owner, expiresAt: now()->subMinute());
        $deleted = $this->makeStory($owner);
        $deleted->delete();

        $this->actingAsToken($fan)->postJson('/api/stories/'.$expired->id.'/likes')->assertForbidden();
        $this->actingAsToken($fan)->postJson('/api/stories/'.$deleted->id.'/likes')->assertNotFound();

        $this->assertSame(0, DB::table('story_likes')->count());
    }

    public function test_owner_can_remove_a_legacy_self_like(): void
    {
        $owner = $this->makeUser();
        $story = $this->makeStory($owner);
        DB::table('story_likes')->insert([
            'story_id' => $story->id,
            'user_id' => $owner->id,
            'created_at' => now(),
        ]);

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id.'/likes')
            ->assertOk()
            ->assertJsonPath('likes_count', 0);

        $this->assertDatabaseMissing('story_likes', ['story_id' => $story->id, 'user_id' => $owner->id]);
    }

    public function test_blocked_viewer_cannot_like_public_story(): void
    {
        $owner = $this->makeUser();
        $blockedViewer = $this->makeUser();
        $story = $this->makeStory($owner);

        app(MatchingService::class)->block($owner, $blockedViewer, null);

        $this->actingAsToken($blockedViewer)->postJson('/api/stories/'.$story->id.'/likes')->assertForbidden();

        $this->assertDatabaseMissing('story_likes', ['story_id' => $story->id, 'user_id' => $blockedViewer->id]);
    }

    public function test_service_level_self_like_guard_blocks_direct_calls(): void
    {
        $owner = $this->makeUser();
        $story = $this->makeStory($owner);

        try {
            app(StoryService::class)->like($story, $owner);
            $this->fail('Expected HttpException for self-like via service.');
        } catch (HttpException $exception) {
            $this->assertSame(403, $exception->getStatusCode());
        }

        $this->assertDatabaseMissing('story_likes', ['story_id' => $story->id, 'user_id' => $owner->id]);
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create(['nickname' => 'User '.$user->id]);

        return $user;
    }

    private function makeStory(User $owner, string $visibility = 'public', mixed $expiresAt = null): Story
    {
        return Story::create([
            'user_id' => $owner->id,
            'media_path' => 'stories/'.$owner->id.'/'.uniqid('story_', true).'.jpg',
            'media_type' => 'image',
            'caption' => 'Self-like test',
            'duration_seconds' => 5,
            'visibility' => $visibility,
            'expires_at' => $expiresAt ?? now()->addHours(24),
        ]);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
