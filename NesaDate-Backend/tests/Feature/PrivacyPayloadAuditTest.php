<?php

namespace Tests\Feature;

use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PrivacyPayloadAuditTest extends TestCase
{
    use RefreshDatabase;

    public function test_like_responses_do_not_expose_other_user_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();

        $store = $this->actingAsToken($viewer)->postJson('/api/likes', ['user_id' => $other->id]);
        $store->assertCreated();
        $this->assertNoSensitiveUserData($store->json(), $other);

        $sent = $this->actingAsToken($viewer)->getJson('/api/likes/sent');
        $sent->assertOk();
        $this->assertNoSensitiveUserData($sent->json(), $other);

        $received = $this->actingAsToken($other)->getJson('/api/likes/received');
        $received->assertOk();
        $this->assertNoSensitiveUserData($received->json(), $other);
        $this->assertArrayNotHasKey('email', $received->json('data.0.user') ?? []);
    }

    public function test_match_responses_do_not_expose_other_user_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();

        // Mutual like through the API also exercises the embedded match object.
        $this->actingAsToken($viewer)->postJson('/api/likes', ['user_id' => $other->id])->assertCreated();
        $mutual = $this->actingAsToken($other)->postJson('/api/likes', ['user_id' => $viewer->id]);
        $mutual->assertCreated()->assertJsonPath('matched', true);
        $this->assertNoSensitiveUserData($mutual->json(), $other);
        $this->assertNoSensitiveUserData($mutual->json('match'), $other);

        $matches = $this->actingAsToken($viewer)->getJson('/api/matches');
        $matches->assertOk();
        $this->assertNoSensitiveUserData($matches->json(), $other);
        $this->assertArrayNotHasKey('email', $matches->json('data.0.other_user') ?? []);
    }

    public function test_favorite_responses_do_not_expose_other_user_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();

        $store = $this->actingAsToken($viewer)->postJson('/api/favorites', ['user_id' => $other->id]);
        $store->assertCreated();
        $this->assertNoSensitiveUserData($store->json(), $other);

        $index = $this->actingAsToken($viewer)->getJson('/api/favorites');
        $index->assertOk();
        $this->assertNoSensitiveUserData($index->json(), $other);
        $this->assertArrayNotHasKey('email', $index->json('data.0.user') ?? []);
    }

    public function test_blocked_user_responses_do_not_expose_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();

        $store = $this->actingAsToken($viewer)->postJson('/api/blocked-users', ['user_id' => $other->id]);
        $store->assertCreated();
        $this->assertNoSensitiveUserData($store->json(), $other);
        $this->assertSame($other->id, $store->json('data.user.id'));
        $this->assertArrayNotHasKey('email', $store->json('data.user') ?? []);

        $index = $this->actingAsToken($viewer)->getJson('/api/blocked-users');
        $index->assertOk();
        $this->assertNoSensitiveUserData($index->json(), $other);
    }

    public function test_conversation_responses_do_not_expose_other_user_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser(['allow_messages' => 'everyone']);

        $direct = $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $other->id]);
        $direct->assertSuccessful();
        $this->assertNoSensitiveUserData($direct->json(), $other);
        $conversationId = $direct->json('data.id');

        $this->actingAsToken($other)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Halo dari dia',
        ])->assertCreated();

        $list = $this->actingAsToken($viewer)->getJson('/api/conversations');
        $list->assertOk();
        $this->assertNoSensitiveUserData($list->json(), $other);

        $show = $this->actingAsToken($viewer)->getJson('/api/conversations/'.$conversationId);
        $show->assertOk();
        $this->assertNoSensitiveUserData($show->json(), $other);
        $this->assertArrayNotHasKey('email', $show->json('data.other_user') ?? []);

        $messages = $this->actingAsToken($viewer)->getJson('/api/conversations/'.$conversationId.'/messages');
        $messages->assertOk();
        $this->assertNoSensitiveUserData($messages->json(), $other);
        $this->assertArrayNotHasKey('email', $messages->json('data.0.sender') ?? []);
    }

    public function test_group_conversation_members_do_not_expose_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();
        $third = $this->makeUser(['name' => 'Third']);

        $group = $this->actingAsToken($viewer)->postJson('/api/conversations/group', [
            'name' => 'Grup audit',
            'member_ids' => [$other->id, $third->id],
        ]);
        $group->assertCreated();
        $this->assertNoSensitiveUserData($group->json(), $other);

        $show = $this->actingAsToken($viewer)->getJson('/api/conversations/'.$group->json('data.id'));
        $show->assertOk();
        $this->assertNoSensitiveUserData($show->json(), $other);
        foreach ($show->json('data.members') as $member) {
            $this->assertArrayNotHasKey('email', $member['user'] ?? []);
        }
    }

    public function test_story_feed_does_not_expose_other_user_account_fields(): void
    {
        $viewer = $this->viewer();
        $other = $this->otherUser();
        Story::create([
            'user_id' => $other->id,
            'media_path' => 'stories/'.$other->id.'/feed.jpg',
            'media_type' => 'image',
            'caption' => 'Feed',
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);

        $feed = $this->actingAsToken($viewer)->getJson('/api/stories/feed');
        $feed->assertOk();
        $this->assertNoSensitiveUserData($feed->json(), $other);
        $this->assertArrayNotHasKey('email', $feed->json('data.0.user') ?? []);
    }

    public function test_own_account_endpoints_still_return_own_email(): void
    {
        $viewer = $this->viewer();

        $this->actingAsToken($viewer)->getJson('/api/user')
            ->assertOk()
            ->assertJsonPath('data.email', $viewer->email);

        $profile = $this->actingAsToken($viewer)->getJson('/api/profile');
        $profile->assertOk();
        $this->assertSame($viewer->email, $profile->json('data.user.email'));
    }

    /**
     * Recursively assert that a payload contains neither the other user's
     * email value nor account-internal keys anywhere (including nested).
     */
    private function assertNoSensitiveUserData(mixed $payload, User $other): void
    {
        $json = (string) json_encode($payload);
        $this->assertStringNotContainsString($other->email, $json);
        $this->assertStringNotContainsString('remember_token', $json);

        $keys = [];
        $walk = function ($value) use (&$walk, &$keys): void {
            if (is_array($value)) {
                foreach ($value as $key => $child) {
                    if (is_string($key)) {
                        $keys[] = $key;
                    }
                    $walk($child);
                }
            }
        };
        $walk($payload);

        foreach (['email', 'password', 'remember_token', 'is_active', 'last_active_at', 'email_verified_at'] as $forbidden) {
            $this->assertNotContains($forbidden, $keys, "Payload leaked sensitive key: {$forbidden}");
        }
    }

    private function viewer(): User
    {
        return $this->makeUser(['name' => 'Viewer'], [], ['email' => 'viewer@example.com']);
    }

    private function otherUser(array $settings = []): User
    {
        $other = $this->makeUser(
            ['name' => 'Other'],
            array_merge(['profile_visibility' => 'public'], $settings),
            ['email' => 'victim-secret@example.com'],
        );
        $other->forceFill(['role' => 'admin'])->save();

        return $other->fresh();
    }

    /**
     * @param  array<string, mixed>  $profile
     * @param  array<string, mixed>  $settings
     * @param  array<string, mixed>  $userAttributes
     */
    private function makeUser(array $profile = [], array $settings = [], array $userAttributes = []): User
    {
        $user = User::factory()->create($userAttributes);
        $user->profile()->create(array_merge([
            'nickname' => 'User '.$user->id,
            'gender' => 'male',
            'connection_preference' => 'everyone',
            'profile_completed_at' => now(),
            'is_discoverable' => true,
        ], $profile));

        if ($settings !== []) {
            $user->settings()->create($settings);
        }

        return $user->fresh(['profile', 'settings']);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
