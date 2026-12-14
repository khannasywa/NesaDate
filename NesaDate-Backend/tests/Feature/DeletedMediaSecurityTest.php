<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Message;
use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class DeletedMediaSecurityTest extends TestCase
{
    use RefreshDatabase;

    public function test_expired_story_media_cannot_be_accessed(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'stories/'.$owner->id.'/expired.jpg', now()->subMinute());

        $response = $this->actingAsToken($owner)->get('/api/stories/'.$story->id.'/media');
        $response->assertForbidden();
        $this->assertStringNotContainsString('story-bytes', (string) $response->getContent());
    }

    public function test_soft_deleted_story_media_is_removed_and_no_longer_served(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/deleted.jpg';
        $story = $this->makeStory($owner, $path);

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id)->assertOk();

        $this->assertTrue(Story::withTrashed()->findOrFail($story->id)->trashed());
        Storage::disk('private')->assertMissing($path);

        $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/media')->assertNotFound();
    }

    public function test_shared_story_media_survives_until_last_reference_is_deleted(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/shared.jpg';
        $first = $this->makeStory($owner, $path);
        $second = $this->makeStory($owner, $path);

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$first->id)->assertOk();
        Storage::disk('private')->assertExists($path);
        $this->actingAsToken($owner)->get('/api/stories/'.$second->id.'/media')->assertOk();

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$second->id)->assertOk();
        Storage::disk('private')->assertMissing($path);
    }

    public function test_legacy_public_story_media_is_removed_on_delete(): void
    {
        Storage::fake('private');
        Storage::fake('public');
        $owner = $this->makeUser();
        $path = 'stories/'.$owner->id.'/legacy.jpg';
        $story = $this->makeStory($owner, $path, putOnPrivate: false);
        Storage::disk('public')->put($path, 'legacy-bytes');

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id)->assertOk();

        Storage::disk('public')->assertMissing($path);
    }

    public function test_non_owner_cannot_delete_story_or_reach_its_media(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $path = 'stories/'.$owner->id.'/private.jpg';
        $story = $this->makeStory($owner, $path, visibility: 'private');

        $this->actingAsToken($stranger)->deleteJson('/api/stories/'.$story->id)->assertForbidden();
        Storage::disk('private')->assertExists($path);

        $response = $this->actingAsToken($stranger)->get('/api/stories/'.$story->id.'/media');
        $response->assertForbidden();
        $this->assertStringNotContainsString('story-bytes', (string) $response->getContent());
    }

    public function test_story_delete_does_not_touch_files_outside_stories_directory(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $path = 'avatars/'.$owner->id.'/keep.jpg';
        $story = $this->makeStory($owner, $path);

        $this->actingAsToken($owner)->deleteJson('/api/stories/'.$story->id)->assertOk();

        Storage::disk('private')->assertExists($path);
    }

    public function test_deleted_message_attachment_is_removed_and_no_longer_served(): void
    {
        Storage::fake('private');
        $sender = $this->makeUser();
        $member = $this->makeUser();
        $conversation = $this->makeGroupConversation([$sender, $member]);
        $path = 'chat/messages/msg-delete.jpg';
        $message = $this->makeMessage($conversation, $sender, $path);

        $this->actingAsToken($sender)->deleteJson('/api/messages/'.$message->id)->assertOk();

        $this->assertTrue(Message::withTrashed()->findOrFail($message->id)->trashed());
        Storage::disk('private')->assertMissing($path);

        $this->actingAsToken($member)->getJson('/api/messages/'.$message->id.'/media')->assertNotFound();
    }

    public function test_shared_message_media_survives_until_last_reference_is_deleted(): void
    {
        Storage::fake('private');
        $sender = $this->makeUser();
        $member = $this->makeUser();
        $conversation = $this->makeGroupConversation([$sender, $member]);
        $path = 'chat/messages/shared.jpg';
        $first = $this->makeMessage($conversation, $sender, $path);
        $second = $this->makeMessage($conversation, $sender, $path);

        $this->actingAsToken($sender)->deleteJson('/api/messages/'.$first->id)->assertOk();
        Storage::disk('private')->assertExists($path);
        $this->actingAsToken($member)->get('/api/messages/'.$second->id.'/media')->assertOk();

        $this->actingAsToken($sender)->deleteJson('/api/messages/'.$second->id)->assertOk();
        Storage::disk('private')->assertMissing($path);
    }

    public function test_non_member_cannot_delete_message_or_access_its_media(): void
    {
        Storage::fake('private');
        $sender = $this->makeUser();
        $member = $this->makeUser();
        $outsider = $this->makeUser();
        $conversation = $this->makeGroupConversation([$sender, $member]);
        $path = 'chat/messages/secret.jpg';
        $message = $this->makeMessage($conversation, $sender, $path);

        $this->actingAsToken($outsider)->deleteJson('/api/messages/'.$message->id)->assertForbidden();
        Storage::disk('private')->assertExists($path);

        $response = $this->actingAsToken($outsider)->get('/api/messages/'.$message->id.'/media');
        $response->assertForbidden();
        $this->assertStringNotContainsString('chat-bytes', (string) $response->getContent());
    }

    public function test_missing_media_file_returns_404_without_leaking_content(): void
    {
        Storage::fake('private');
        $owner = $this->makeUser();
        $story = $this->makeStory($owner, 'stories/'.$owner->id.'/missing.jpg', putFile: false);

        $response = $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/media');
        $response->assertNotFound();
        $this->assertStringNotContainsString('story-bytes', (string) $response->getContent());
    }

    public function test_orphan_media_without_a_record_cannot_be_accessed(): void
    {
        Storage::fake('private');
        $user = $this->makeUser();
        Storage::disk('private')->put('chat/messages/orphan.jpg', 'orphan-bytes');
        Storage::disk('private')->put('stories/'.$user->id.'/orphan.jpg', 'orphan-bytes');

        $messageResponse = $this->actingAsToken($user)->get('/api/messages/999999/media');
        $messageResponse->assertNotFound();
        $this->assertStringNotContainsString('orphan-bytes', (string) $messageResponse->getContent());

        $storyResponse = $this->actingAsToken($user)->get('/api/stories/999999/media');
        $storyResponse->assertNotFound();
        $this->assertStringNotContainsString('orphan-bytes', (string) $storyResponse->getContent());
    }

    public function test_legacy_public_media_still_requires_authorization(): void
    {
        Storage::fake('private');
        Storage::fake('public');
        $owner = $this->makeUser();
        $stranger = $this->makeUser();
        $path = 'stories/'.$owner->id.'/legacy.jpg';
        $story = $this->makeStory($owner, $path, visibility: 'private', putOnPrivate: false);
        Storage::disk('public')->put($path, 'legacy-bytes');

        $response = $this->actingAsToken($stranger)->get('/api/stories/'.$story->id.'/media');
        $response->assertForbidden();
        $this->assertStringNotContainsString('legacy-bytes', (string) $response->getContent());

        $this->actingAsToken($owner)->get('/api/stories/'.$story->id.'/media')->assertOk();
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create(['nickname' => 'User '.$user->id]);

        return $user;
    }

    private function makeStory(User $owner, string $path, mixed $expiresAt = null, string $visibility = 'public', bool $putFile = true, bool $putOnPrivate = true): Story
    {
        if ($putFile && $putOnPrivate) {
            Storage::disk('private')->put($path, 'story-bytes');
        }

        return Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => 'Deleted media test',
            'duration_seconds' => 5,
            'visibility' => $visibility,
            'expires_at' => $expiresAt ?? now()->addHours(24),
        ]);
    }

    /**
     * @param  array<int, User>  $members
     */
    private function makeGroupConversation(array $members): Conversation
    {
        $conversation = Conversation::create([
            'type' => 'group',
            'name' => 'Deleted media group',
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

    private function makeMessage(Conversation $conversation, User $sender, string $path): Message
    {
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
