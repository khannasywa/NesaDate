<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ConversationApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_conversation_list_requires_authentication(): void
    {
        $this->getJson('/api/conversations')->assertUnauthorized();
    }

    public function test_conversation_endpoints_require_authentication(): void
    {
        $this->getJson('/api/conversations/1')->assertUnauthorized();
        $this->getJson('/api/conversations/1/messages')->assertUnauthorized();
        $this->postJson('/api/conversations/direct', ['user_id' => 1])->assertUnauthorized();
    }

    public function test_user_can_list_conversations_they_belong_to(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser(['name' => 'Other User']);

        $this->actingAsToken($user)->postJson('/api/conversations/direct', [
            'user_id' => $other->id,
        ])->assertCreated();

        $response = $this->actingAsToken($user)->getJson('/api/conversations');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.type', 'direct')
            ->assertJsonPath('data.0.other_user.user_id', $other->id);
    }

    public function test_user_can_view_own_conversation_only(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser(['name' => 'Other User']);

        $create = $this->actingAsToken($user)->postJson('/api/conversations/direct', [
            'user_id' => $other->id,
        ])->assertCreated();

        $conversationId = $create->json('data.id');

        $this->actingAsToken($user)->getJson('/api/conversations/'.$conversationId)
            ->assertOk()
            ->assertJsonPath('data.id', $conversationId);

        $stranger = $this->makeUser(['name' => 'Stranger']);

        $this->actingAsToken($stranger)->getJson('/api/conversations/'.$conversationId)
            ->assertForbidden();
    }

    public function test_non_member_cannot_access_messages(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser();

        $create = $this->actingAsToken($user)->postJson('/api/conversations/direct', [
            'user_id' => $other->id,
        ])->assertCreated();

        $conversationId = $create->json('data.id');

        $stranger = $this->makeUser(['name' => 'Stranger']);

        $this->actingAsToken($stranger)->getJson('/api/conversations/'.$conversationId.'/messages')
            ->assertForbidden();
    }

    public function test_creator_can_create_group_conversation(): void
    {
        $owner = $this->makeUser();
        $member = $this->makeUser();

        $response = $this->actingAsToken($owner)->postJson('/api/conversations/group', [
            'name' => 'Grup Keren',
            'member_ids' => [$member->id],
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.type', 'group')
            ->assertJsonPath('data.name', 'Grup Keren')
            ->assertJsonPath('data.role', 'owner');

        $conversationId = $response->json('data.id');

        $this->actingAsToken($member)->getJson('/api/conversations/'.$conversationId)
            ->assertOk();
    }

    public function test_left_group_member_cannot_access_conversation(): void
    {
        $owner = $this->makeUser();
        $member = $this->makeUser();

        $create = $this->actingAsToken($owner)->postJson('/api/conversations/group', [
            'name' => 'Grup Keluar',
            'member_ids' => [$member->id],
        ])->assertCreated();

        $conversationId = $create->json('data.id');

        $this->actingAsToken($member)->deleteJson('/api/conversations/'.$conversationId.'/members/'.$member->id)
            ->assertOk();

        $this->actingAsToken($member)->getJson('/api/conversations/'.$conversationId)
            ->assertForbidden();
    }

    public function test_group_admins_can_manage_members(): void
    {
        $owner = $this->makeUser();
        $admin = $this->makeUser();
        $target = $this->makeUser();

        $create = $this->actingAsToken($owner)->postJson('/api/conversations/group', [
            'name' => 'Grup Admin',
            'member_ids' => [$admin->id, $target->id],
        ])->assertCreated();

        $conversationId = $create->json('data.id');

        $this->actingAsToken($owner)->patchJson('/api/conversations/'.$conversationId.'/members/'.$admin->id, [
            'role' => 'admin',
        ])->assertOk()->assertJsonPath('data.role', 'admin');

        $added = $this->makeUser(['name' => 'Dibawa Admin']);

        $this->actingAsToken($admin)->postJson('/api/conversations/'.$conversationId.'/members', [
            'user_ids' => [$added->id],
        ])->assertCreated();

        $this->actingAsToken($owner)->patchJson('/api/conversations/'.$conversationId.'/members/'.$owner->id, [
            'role' => 'member',
        ])->assertUnprocessable();
    }

    public function test_conversation_list_hides_other_profile_when_private(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser(['name' => 'PrivateOther']);
        $other->settings()->updateOrCreate(['user_id' => $other->id], ['profile_visibility' => 'private', 'allow_messages' => 'everyone']);

        $this->actingAsToken($user)->postJson('/api/conversations/direct', [
            'user_id' => $other->id,
        ])->assertCreated();

        $res = $this->actingAsToken($user)->getJson('/api/conversations');
        $res->assertOk();
        $res->assertJsonPath('data.0.other_user.profile_hidden', true);
        $res->assertJsonPath('data.0.other_user.nickname', null);
    }

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);

        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
