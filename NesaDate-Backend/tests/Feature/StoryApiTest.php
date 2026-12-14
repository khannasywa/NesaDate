<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class StoryApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_story_feed_requires_authentication(): void
    {
        $this->getJson('/api/stories/feed')->assertUnauthorized();
    }

    public function test_user_can_upload_image_story(): void
    {
        Storage::fake('private');

        $user = $this->makeUser();

        $response = $this->actingAsToken($user)->post('/api/stories', [
            'media' => UploadedFile::fake()->image('story.jpg', 1080, 1920),
            'caption' => 'Halo story',
            'visibility' => 'public',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.media_type', 'image')
            ->assertJsonPath('data.visibility', 'public');

        $this->assertNotNull($response->json('data.media_path'));
        Storage::disk('private')->assertExists($response->json('data.media_path'));

        $story = Story::findOrFail($response->json('data.id'));
        $this->assertTrue($story->expires_at->greaterThan($story->created_at));
    }

    public function test_user_can_upload_video_story(): void
    {
        Storage::fake('private');

        $user = $this->makeUser();

        $response = $this->actingAsToken($user)->post('/api/stories', [
            'media' => UploadedFile::fake()->create('story.mp4', 1024, 'video/mp4'),
            'visibility' => 'public',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.media_type', 'video');
    }

    public function test_story_upload_rejects_invalid_type(): void
    {
        Storage::fake('private');

        $user = $this->makeUser();

        $response = $this->actingAsToken($user)->post('/api/stories', [
            'media' => UploadedFile::fake()->create('doc.pdf', 100, 'application/pdf'),
        ]);

        $response->assertUnprocessable();
    }

    public function test_story_feed_visibility_rules_match_matches_and_private(): void
    {
        $viewer = $this->makeUser();
        $public = $this->makeUser(['name' => 'Public Poster']);
        $matchesOnly = $this->makeUser(['name' => 'Matches Poster']);
        $privateUser = $this->makeUser(['name' => 'Private Poster']);

        $this->createMutualMatch($viewer, $matchesOnly);

        $this->makeStory($public, ['visibility' => 'public']);
        $this->makeStory($matchesOnly, ['visibility' => 'matches']);
        $this->makeStory($privateUser, ['visibility' => 'private']);
        $ownPrivate = $this->makeStory($viewer, ['visibility' => 'private']);

        $response = $this->actingAsToken($viewer)->getJson('/api/stories/feed');

        $response->assertOk();

        $ids = collect($response->json('data'))->pluck('id')->all();

        $this->assertContains($ownPrivate->id, $ids);
        $this->assertTrue(collect($response->json('data'))->pluck('user_id')->contains($public->id));
        $this->assertTrue(collect($response->json('data'))->pluck('user_id')->contains($matchesOnly->id));
        $this->assertFalse(collect($response->json('data'))->pluck('user_id')->contains($privateUser->id));
    }

    public function test_expired_stories_do_not_appear_in_feed(): void
    {
        $viewer = $this->makeUser();
        $poster = $this->makeUser(['name' => 'Poster']);

        $this->makeStory($poster, ['visibility' => 'public']);
        $expired = Story::create([
            'user_id' => $poster->id,
            'media_path' => 'stories/'.$poster->id.'/expired.jpg',
            'media_type' => 'image',
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->subMinute(),
            'created_at' => now()->subHours(25),
        ]);

        $response = $this->actingAsToken($viewer)->getJson('/api/stories/feed');

        $response->assertOk();

        $ids = collect($response->json('data'))->pluck('id')->all();
        $this->assertNotContains($expired->id, $ids);
    }

    public function test_views_are_not_duplicated(): void
    {
        $viewer = $this->makeUser();
        $poster = $this->makeUser(['name' => 'Poster']);

        $story = $this->makeStory($poster, ['visibility' => 'public']);

        $this->actingAsToken($viewer)->postJson('/api/stories/'.$story->id.'/views')
            ->assertOk()
            ->assertJsonPath('viewed', true);

        $this->actingAsToken($viewer)->postJson('/api/stories/'.$story->id.'/views')
            ->assertOk()
            ->assertJsonPath('viewed', false);

        $this->assertDatabaseCount('story_views', 1);
    }

    public function test_likes_are_not_duplicated_and_can_be_removed(): void
    {
        $viewer = $this->makeUser();
        $poster = $this->makeUser(['name' => 'Poster']);

        $story = $this->makeStory($poster, ['visibility' => 'public']);

        $this->actingAsToken($viewer)->postJson('/api/stories/'.$story->id.'/likes')
            ->assertCreated()
            ->assertJsonPath('liked', true);

        $this->actingAsToken($viewer)->postJson('/api/stories/'.$story->id.'/likes')
            ->assertOk()
            ->assertJsonPath('liked', true);

        $this->assertDatabaseCount('story_likes', 1);

        $this->actingAsToken($viewer)->deleteJson('/api/stories/'.$story->id.'/likes')
            ->assertOk()
            ->assertJsonPath('liked', false);

        $this->assertDatabaseCount('story_likes', 0);
    }

    public function test_only_owner_can_delete_story(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $other = $this->makeUser(['name' => 'Other']);

        $story = $this->makeStory($owner, ['visibility' => 'public']);

        $this->actingAsToken($other)->deleteJson('/api/stories/'.$story->id)
            ->assertForbidden();

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id)
            ->assertOk();

        $this->assertSoftDeleted('stories', ['id' => $story->id]);
    }

    public function test_story_reply_can_be_sent_from_message_api(): void
    {
        $viewer = $this->makeUser(['name' => 'Viewer']);
        $poster = $this->makeUser(['name' => 'Poster']);

        $story = $this->makeStory($poster, ['visibility' => 'public']);

        $conversation = $this->openDirect($viewer, $poster);

        $response = $this->actingAsToken($viewer)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'story_reply',
            'body' => 'Balasan story',
            'story_id' => $story->id,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.type', 'story_reply')
            ->assertJsonPath('data.story_id', $story->id);

        $this->assertDatabaseHas('messages', [
            'type' => 'story_reply',
            'story_id' => $story->id,
        ]);
    }

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);

        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function makeStory(User $user, array $overrides = []): Story
    {
        return Story::create(array_merge([
            'user_id' => $user->id,
            'media_path' => 'stories/'.$user->id.'/'.uniqid('story_', true).'.jpg',
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ], $overrides));
    }

    private function createMutualMatch(User $a, User $b): void
    {
        $this->actingAsToken($a)->postJson('/api/likes', ['user_id' => $b->id])->assertCreated();
        $this->actingAsToken($b)->postJson('/api/likes', ['user_id' => $a->id])->assertCreated();
    }

    private function openDirect(User $a, User $b): Conversation
    {
        $response = $this->actingAsToken($a)->postJson('/api/conversations/direct', [
            'user_id' => $b->id,
        ]);

        $response->assertSuccessful();

        return Conversation::findOrFail($response->json('data.id'));
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
