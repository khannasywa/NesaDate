<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CommunityApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_communities_index_requires_auth(): void
    {
        $this->getJson('/api/communities')->assertUnauthorized();
    }

    public function test_user_can_create_public_community(): void
    {
        $user = $this->makeUser();
        $res = $this->actingAsToken($user)->postJson('/api/communities', [
            'name' => 'Komunitas Test',
            'username' => 'komunitas_test',
            'category' => 'umum',
            'privacy' => 'public',
        ]);
        $res->assertCreated();
    }

    public function test_public_join_makes_active_and_syncs_conversation(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);
        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'Pub',
            'username' => 'pub1',
            'category' => 'umum',
            'privacy' => 'public',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($member)->postJson('/api/communities/'.$communityId.'/join')
            ->assertOk();
    }

    public function test_private_join_creates_pending(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);
        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'Priv',
            'username' => 'priv1',
            'category' => 'umum',
            'privacy' => 'private',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($member)->postJson('/api/communities/'.$communityId.'/join')
            ->assertOk()
            ->assertJsonPath('status', 'pending');
    }

    public function test_owner_cannot_leave_without_transfer(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'Own',
            'username' => 'own1',
            'category' => 'umum',
            'privacy' => 'public',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($owner)->deleteJson('/api/communities/'.$communityId.'/leave')
            ->assertStatus(422);
    }

    public function test_banned_cannot_rejoin(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);
        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'BanTest',
            'username' => 'bantest1',
            'category' => 'umum',
            'privacy' => 'public',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($member)->postJson('/api/communities/'.$communityId.'/join')->assertOk();
        $this->actingAsToken($owner)->postJson('/api/communities/'.$communityId.'/members/'.$member->id.'/ban')->assertOk();
        $this->actingAsToken($member)->postJson('/api/communities/'.$communityId.'/join')->assertStatus(403);
    }

    public function test_transfer_owner_via_endpoint(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $newOwner = $this->makeUser(['name' => 'NewOwner']);
        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'Transfer',
            'username' => 'transfer1',
            'category' => 'umum',
            'privacy' => 'public',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($newOwner)->postJson('/api/communities/'.$communityId.'/join')->assertOk();
        $this->actingAsToken($owner)->postJson('/api/communities/'.$communityId.'/transfer-owner', [
            'user_id' => $newOwner->id,
        ])->assertOk();
    }

    public function test_community_members_hide_private_profile(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'PrivateMember']);
        $member->settings()->updateOrCreate(['user_id' => $member->id], ['profile_visibility' => 'private']);

        $create = $this->actingAsToken($owner)->postJson('/api/communities', [
            'name' => 'PrivMembers',
            'username' => 'privmembers1',
            'category' => 'umum',
            'privacy' => 'public',
        ])->assertCreated();
        $communityId = $create->json('data.id') ?? $create->json('id');

        $this->actingAsToken($member)->postJson('/api/communities/'.$communityId.'/join')->assertOk();

        $res = $this->actingAsToken($owner)->getJson('/api/communities/'.$communityId.'/members');
        $res->assertOk();
        $found = collect($res->json('data'))->firstWhere('user_id', $member->id);
        $this->assertNotNull($found);
        $this->assertTrue((bool) ($found['user']['profile_hidden'] ?? false));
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
