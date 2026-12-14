<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MessageApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_user_can_send_text_message_and_last_message_is_updated(): void
    {
        [$user, $other] = $this->makeDirectPair();

        $conversation = $this->openDirect($user, $other);

        $response = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'text',
            'body' => 'Halo dari test!',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.type', 'text')
            ->assertJsonPath('data.body', 'Halo dari test!')
            ->assertJsonPath('data.sender_id', $user->id);

        $conversation->refresh();

        $this->assertNotNull($conversation->last_message_id);
        $this->assertNotNull($conversation->last_message_at);
        $this->assertDatabaseHas('messages', [
            'conversation_id' => $conversation->id,
            'type' => 'text',
            'body' => 'Halo dari test!',
        ]);
    }

    public function test_user_can_send_image_message(): void
    {
        Storage::fake('private');

        [$user, $other] = $this->makeDirectPair();

        $conversation = $this->openDirect($user, $other);

        $response = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'image',
            'image' => UploadedFile::fake()->image('chat.jpg', 640, 480),
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.type', 'image');

        $this->assertNotNull($response->json('data.media_path'));
        Storage::disk('private')->assertExists($response->json('data.media_path'));
    }

    public function test_user_can_send_story_reply_in_direct_chat(): void
    {
        [$user, $other] = $this->makeDirectPair();

        $story = $this->makeStory($other);

        $conversation = $this->openDirect($user, $other);

        $response = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'story_reply',
            'body' => 'Keren story nya!',
            'story_id' => $story->id,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.type', 'story_reply')
            ->assertJsonPath('data.story_id', $story->id);

        $this->assertDatabaseHas('messages', [
            'conversation_id' => $conversation->id,
            'type' => 'story_reply',
            'story_id' => $story->id,
        ]);
    }

    public function test_messages_are_paginated_and_ordered_oldest_to_newest_in_page(): void
    {
        [$user, $other] = $this->makeDirectPair();

        $conversation = $this->openDirect($user, $other);

        for ($i = 1; $i <= 5; $i++) {
            $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
                'type' => 'text',
                'body' => 'Pesan '.$i,
            ])->assertCreated();
        }

        $response = $this->actingAsToken($user)->getJson('/api/conversations/'.$conversation->id.'/messages?per_page=2');

        $response->assertOk()
            ->assertJsonCount(2, 'data');

        $ids = collect($response->json('data'))->pluck('id')->all();
        $this->assertTrue($ids[0] < $ids[1]);
        $this->assertTrue($response->json('meta.has_more'));
    }

    public function test_unread_count_and_read_status_work(): void
    {
        [$user, $other] = $this->makeDirectPair();

        $conversation = $this->openDirect($user, $other);

        $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'text',
            'body' => 'Satu',
        ])->assertCreated();

        $m2 = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'text',
            'body' => 'Dua',
        ])->assertCreated();

        $list = $this->actingAsToken($other)->getJson('/api/conversations');
        $list->assertOk();

        $conversationData = collect($list->json('data'))->firstWhere('id', $conversation->id);
        $this->assertSame(2, (int) $conversationData['unread_count']);

        $this->actingAsToken($other)->postJson('/api/conversations/'.$conversation->id.'/read', [
            'last_read_message_id' => $m2->json('data.id'),
        ])->assertOk();

        $listAfter = $this->actingAsToken($other)->getJson('/api/conversations');
        $conversationDataAfter = collect($listAfter->json('data'))->firstWhere('id', $conversation->id);
        $this->assertSame(0, (int) $conversationDataAfter['unread_count']);
    }

    public function test_user_who_left_group_cannot_send_or_read_messages(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);

        $create = $this->actingAsToken($owner)->postJson('/api/conversations/group', [
            'name' => 'Grup Test',
            'member_ids' => [$member->id],
        ])->assertCreated();

        $conversationId = $create->json('data.id');

        $this->actingAsToken($member)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Sebelum keluar',
        ])->assertCreated();

        $this->actingAsToken($member)->deleteJson('/api/conversations/'.$conversationId.'/members/'.$member->id)
            ->assertOk();

        $this->actingAsToken($member)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Setelah keluar',
        ])->assertForbidden();

        $this->actingAsToken($member)->getJson('/api/conversations/'.$conversationId.'/messages')
            ->assertForbidden();
    }

    public function test_sender_can_soft_delete_message(): void
    {
        [$user, $other] = $this->makeDirectPair();

        $conversation = $this->openDirect($user, $other);

        $sent = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'text',
            'body' => 'Akan dihapus',
        ])->assertCreated();

        $messageId = $sent->json('data.id');

        $this->actingAsToken($user)->deleteJson('/api/messages/'.$messageId)
            ->assertOk()
            ->assertJsonPath('data.id', $messageId);

        $this->assertSoftDeleted('messages', ['id' => $messageId]);
    }

    public function test_reply_to_message_must_belong_to_same_conversation(): void
    {
        [$user, $other] = $this->makeDirectPair();
        $third = $this->makeUser(['name' => 'Third']);

        $conversationA = $this->openDirect($user, $other);
        $conversationB = $this->openDirect($user, $third);

        $messageInB = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversationB->id.'/messages', [
            'type' => 'text',
            'body' => 'Di percakapan B',
        ])->assertCreated();

        $response = $this->actingAsToken($user)->postJson('/api/conversations/'.$conversationA->id.'/messages', [
            'type' => 'text',
            'body' => 'Balas pesan salah',
            'reply_to_id' => $messageInB->json('data.id'),
        ]);

        $response->assertUnprocessable()
            ->assertJsonValidationErrors(['reply_to_id']);
    }

    public function test_messages_hide_sender_profile_when_sender_private(): void
    {
        [$user, $other] = $this->makeDirectPair();
        $other->settings()->updateOrCreate(['user_id' => $other->id], ['profile_visibility' => 'private', 'allow_messages' => 'everyone']);

        $conversation = $this->openDirect($user, $other);

        $this->actingAsToken($other)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'text',
            'body' => 'Hello',
        ])->assertCreated();

        $res = $this->actingAsToken($user)->getJson('/api/conversations/'.$conversation->id.'/messages');
        $res->assertOk();
        // sender is 'other' (private) when viewed by 'user' -> should be hidden
        $this->assertTrue((bool) ($res->json('data.0.sender.profile_hidden') ?? false));
    }

    public function test_story_reply_rejected_when_story_not_from_other_user(): void
    {
        [$user, $other] = $this->makeDirectPair();
        $stranger = $this->makeUser(['name' => 'Stranger']);
        $strangerStory = $this->makeStory($stranger);
        $conversation = $this->openDirect($user, $other);

        $this->actingAsToken($user)->postJson('/api/conversations/'.$conversation->id.'/messages', [
            'type' => 'story_reply',
            'body' => 'Coba reply story orang lain',
            'story_id' => $strangerStory->id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['story_id']);
    }

    /**
     * @return array{0: User, 1: User}
     */
    private function makeDirectPair(): array
    {
        $user = $this->makeUser(['name' => 'User A']);
        $other = $this->makeUser(['name' => 'User B']);

        return [$user, $other];
    }

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);

        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function openDirect(User $a, User $b): Conversation
    {
        $response = $this->actingAsToken($a)->postJson('/api/conversations/direct', [
            'user_id' => $b->id,
        ]);

        $response->assertSuccessful();

        return Conversation::findOrFail($response->json('data.id'));
    }

    private function makeStory(User $user): Story
    {
        return Story::create([
            'user_id' => $user->id,
            'media_path' => 'stories/'.$user->id.'/seed.jpg',
            'media_type' => 'image',
            'caption' => 'Story seed',
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
