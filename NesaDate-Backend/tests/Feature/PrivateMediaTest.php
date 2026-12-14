<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Message;
use App\Models\Story;
use App\Models\User;
use App\Services\MatchingService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Tests\TestCase;

class PrivateMediaTest extends TestCase
{
    use RefreshDatabase;

    public function test_unauthenticated_user_cannot_access_story_media(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'private');

        $this->getJson('/api/stories/'.$story->id.'/media')->assertUnauthorized();
    }

    public function test_owner_can_access_private_story_media_but_stranger_cannot(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $story = $this->makeStory($owner, 'private');

        $response = $this->actingAsToken($owner)->get('/api/stories/'.$story->id.'/media');
        $response->assertOk()->assertHeader('X-Content-Type-Options', 'nosniff');
        $this->assertInstanceOf(BinaryFileResponse::class, $response->baseResponse);
        $this->assertStringContainsString('private-story-bytes', file_get_contents($response->baseResponse->getFile()->getPathname()));

        $this->actingAsToken($stranger)->getJson('/api/stories/'.$story->id.'/media')->assertForbidden();
    }

    public function test_public_story_media_is_accessible_to_any_authenticated_user(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $story = $this->makeStory($owner, 'public');

        $this->actingAsToken($stranger)->get('/api/stories/'.$story->id.'/media')->assertOk();
    }

    public function test_matches_story_media_requires_an_active_match(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $viewer = $this->makeUser();
        $story = $this->makeStory($owner, 'matches');

        $this->actingAsToken($viewer)->getJson('/api/stories/'.$story->id.'/media')->assertForbidden();

        app(MatchingService::class)->activateMatch($owner, $viewer);

        $this->actingAsToken($viewer)->get('/api/stories/'.$story->id.'/media')->assertOk();
    }

    public function test_conversation_member_can_access_message_media_but_non_member_cannot(): void
    {
        Storage::fake('private');
        $sender = $this->makeUser();
        $member = $this->makeUser();
        $outsider = $this->makeUser();
        $conversation = $this->makeGroupConversation([$sender, $member]);
        $message = $this->makeMessage($conversation, $sender);

        $this->getJson('/api/messages/'.$message->id.'/media')->assertUnauthorized();
        $this->actingAsToken($member)->get('/api/messages/'.$message->id.'/media')->assertOk();
        $this->actingAsToken($outsider)->getJson('/api/messages/'.$message->id.'/media')->assertForbidden();
    }

    public function test_missing_media_file_returns_404(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public', putFile: false);

        $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/media')->assertNotFound();
    }

    public function test_deleted_message_media_is_not_accessible(): void
    {
        Storage::fake('private');
        $sender = $this->makeUser();
        $member = $this->makeUser();
        $conversation = $this->makeGroupConversation([$sender, $member]);
        $message = $this->makeMessage($conversation, $sender);

        $this->actingAsToken($sender)->deleteJson('/api/messages/'.$message->id)->assertOk();
        $this->actingAsToken($member)->getJson('/api/messages/'.$message->id.'/media')->assertNotFound();
    }

    public function test_path_traversal_media_path_is_rejected(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public', putFile: false);
        $story->forceFill(['media_path' => '../secret.txt'])->save();

        $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/media')->assertNotFound();
    }

    public function test_private_media_is_not_served_from_public_storage_url(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public');

        // The public storage route must not serve the private file (it returns
        // 403/404 for files that are not on the public disk).
        $response = $this->actingAsToken($owner)->get('/storage/'.$story->media_path);
        $this->assertNotSame(200, $response->getStatusCode());
        $this->assertStringNotContainsString('private-story-bytes', (string) $response->getContent());
    }

    public function test_story_resource_media_url_uses_authenticated_endpoint(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public');

        $response = $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id);
        $response->assertOk();
        $this->assertStringContainsString('/stories/'.$story->id.'/media', (string) $response->json('data.media_url'));
        $this->assertStringNotContainsString('/storage/', (string) $response->json('data.media_url'));
    }

    public function test_legacy_public_media_is_served_through_authorized_endpoint(): void
    {
        Storage::fake('private');
        Storage::fake('public');
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $story = $this->makeStory($owner, 'private', putFile: false);
        Storage::disk('public')->put($story->media_path, 'legacy-bytes');

        $this->actingAsToken($owner)->get('/api/stories/'.$story->id.'/media')->assertOk();
        $this->actingAsToken($stranger)->getJson('/api/stories/'.$story->id.'/media')->assertForbidden();
    }

    public function test_migrate_private_media_copies_referenced_files_and_keeps_unreferenced_files(): void
    {
        Storage::fake('private');
        Storage::fake('public');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public', putFile: false);
        Storage::disk('public')->put($story->media_path, 'legacy-bytes');
        Storage::disk('public')->put('stories/unreferenced-keep.jpg', 'keep-me');

        $this->artisan('media:migrate-private')->assertSuccessful();

        Storage::disk('private')->assertExists($story->media_path);
        $this->assertSame('legacy-bytes', Storage::disk('private')->get($story->media_path));
        Storage::disk('public')->assertMissing($story->media_path);
        Storage::disk('public')->assertExists('stories/unreferenced-keep.jpg');
    }

    public function test_story_cleanup_deletes_expired_private_media(): void
    {
        Storage::fake('private');
        Storage::fake('public');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public');
        $story->forceFill(['expires_at' => now()->subHour()])->save();

        $this->artisan('stories:cleanup')->assertSuccessful();

        Storage::disk('private')->assertMissing($story->media_path);
        $this->assertTrue(Story::withTrashed()->findOrFail($story->id)->trashed());
    }

    public function test_deleted_story_media_is_not_accessible_and_file_removed_when_unreferenced(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'public');

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id)->assertOk();
        $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/media')->assertNotFound();
        Storage::disk('private')->assertMissing($story->media_path);
    }

    public function test_deleting_one_story_keeps_shared_media_file_when_another_story_still_references_it(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/shared.jpg';
        Storage::disk('private')->put($path, 'shared-bytes');
        $storyA = Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);
        $storyB = Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$storyA->id)->assertOk();
        Storage::disk('private')->assertExists($path);
    }

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);
        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function makeStory(User $owner, string $visibility, bool $putFile = true): Story
    {
        $path = 'stories/'.$owner->id.'/'.uniqid('story_', true).'.jpg';

        if ($putFile) {
            Storage::disk('private')->put($path, 'private-story-bytes');
        }

        return Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => 'Media test',
            'duration_seconds' => 5,
            'visibility' => $visibility,
            'expires_at' => now()->addHours(24),
        ]);
    }

    /**
     * @param  array<int, User>  $members
     */
    private function makeGroupConversation(array $members): Conversation
    {
        $conversation = Conversation::create([
            'type' => 'group',
            'name' => 'Media group',
            'created_by_id' => $members[0]->id,
        ]);

        foreach ($members as $index => $member) {
            DB::table('conversation_members')->insert([
                'conversation_id' => $conversation->id,
                'user_id' => $member->id,
                'role' => $index === 0 ? 'owner' : 'member',
                'joined_at' => now(),
                'left_at' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }

        return $conversation;
    }

    private function makeMessage(Conversation $conversation, User $sender): Message
    {
        $path = 'chat/messages/'.uniqid('msg_', true).'.jpg';
        Storage::disk('private')->put($path, 'chat-bytes');

        $message = new Message([
            'type' => 'image',
            'body' => null,
            'media_path' => $path,
        ]);
        $message->conversation_id = $conversation->id;
        $message->sender_id = $sender->id;
        $message->save();

        return $message;
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
