<?php

namespace Tests\Feature;

use App\Models\Community;
use App\Models\CommunityMember;
use App\Models\CommunityPost;
use App\Models\Conversation;
use App\Models\Notification;
use App\Models\User;
use App\Services\CommunityService;
use App\Services\MatchingService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SecurityRemediationTest extends TestCase
{
    use RefreshDatabase;

    // ---------------------------------------------------------------
    // F-07 — CommunityPost authorship
    // ---------------------------------------------------------------

    public function test_community_post_author_is_authenticated_user_and_cannot_be_forged(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member', 'email' => 'member@example.com']);
        $community = $this->makeCommunity($owner);
        $this->addCommunityMember($community, $member, 'member');

        $response = $this->actingAsToken($member)->postJson('/api/communities/'.$community->id.'/posts', [
            'title' => 'Halo',
            'body' => 'Isi post',
            'author_id' => $owner->id,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.author_id', $member->id)
            ->assertJsonPath('data.author.id', $member->id);

        $post = CommunityPost::findOrFail($response->json('data.id'));
        $this->assertSame($member->id, $post->fresh()->author_id);

        // The real author can still edit the post (updatePost policy branch).
        $this->actingAsToken($member)->patchJson('/api/community-posts/'.$post->id, [
            'title' => 'Halo baru',
        ])->assertOk()->assertJsonPath('data.title', 'Halo baru');
    }

    // ---------------------------------------------------------------
    // F-03 — Sensitive data exposure
    // ---------------------------------------------------------------

    public function test_community_responses_do_not_expose_owner_email(): void
    {
        $owner = $this->makeUser(['name' => 'Owner', 'email' => 'owner-secret@example.com']);
        $viewer = $this->makeUser(['name' => 'Viewer']);
        $community = $this->makeCommunity($owner);

        $index = $this->actingAsToken($viewer)->getJson('/api/communities');
        $index->assertOk();
        $this->assertStringNotContainsString('owner-secret@example.com', (string) $index->getContent());
        $ownerPayload = collect($index->json('data'))->firstWhere('id', $community->id)['owner'];
        $this->assertArrayNotHasKey('email', $ownerPayload);
        $this->assertArrayNotHasKey('password', $ownerPayload);
        $this->assertArrayNotHasKey('role', $ownerPayload);

        $show = $this->actingAsToken($viewer)->getJson('/api/communities/'.$community->id);
        $show->assertOk()->assertJsonPath('data.owner.id', $owner->id);
        $this->assertStringNotContainsString('owner-secret@example.com', (string) $show->getContent());
        $this->assertArrayNotHasKey('email', $show->json('data.owner'));
    }

    public function test_community_post_responses_do_not_expose_author_email(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member', 'email' => 'member-secret@example.com']);
        $community = $this->makeCommunity($owner);
        $this->addCommunityMember($community, $member, 'member');

        $this->actingAsToken($member)->postJson('/api/communities/'.$community->id.'/posts', [
            'title' => 'Halo',
            'body' => 'Isi',
        ])->assertCreated();

        $index = $this->actingAsToken($owner)->getJson('/api/communities/'.$community->id.'/posts');
        $index->assertOk();
        $this->assertStringNotContainsString('member-secret@example.com', (string) $index->getContent());
        $author = $index->json('data.0.author');
        $this->assertSame($member->id, $author['id']);
        $this->assertArrayNotHasKey('email', $author);
        $this->assertArrayNotHasKey('role', $author);
    }

    public function test_notification_responses_do_not_expose_actor_email(): void
    {
        $user = $this->makeUser(['name' => 'Recipient']);
        $actor = $this->makeUser(['name' => 'Actor', 'email' => 'actor-secret@example.com']);
        Notification::create([
            'user_id' => $user->id,
            'actor_id' => $actor->id,
            'type' => 'like',
            'title' => 'Suka',
            'body' => 'Body',
        ]);

        $index = $this->actingAsToken($user)->getJson('/api/notifications');
        $index->assertOk();
        $this->assertStringNotContainsString('actor-secret@example.com', (string) $index->getContent());
        $actorPayload = $index->json('data.0.actor');
        $this->assertSame($actor->id, $actorPayload['id']);
        $this->assertArrayNotHasKey('email', $actorPayload);

        $read = $this->actingAsToken($user)->postJson('/api/notifications/'.$index->json('data.0.id').'/read');
        $read->assertOk();
        $this->assertStringNotContainsString('actor-secret@example.com', (string) $read->getContent());
        $this->assertArrayNotHasKey('email', $read->json('data.actor'));
    }

    public function test_own_profile_endpoints_still_return_own_email(): void
    {
        $user = $this->makeUser(['email' => 'me@example.com']);

        $this->actingAsToken($user)->getJson('/api/user')
            ->assertOk()
            ->assertJsonPath('data.email', 'me@example.com');
    }

    // ---------------------------------------------------------------
    // F-05 — Community moderator authorization
    // ---------------------------------------------------------------

    public function test_moderator_cannot_ban_owner(): void
    {
        [$community, $owner, $moderator] = $this->makeModeratedCommunity();

        $this->actingAsToken($moderator)
            ->postJson('/api/communities/'.$community->id.'/members/'.$owner->id.'/ban')
            ->assertForbidden();

        $this->assertSame('active', $this->communityMember($community, $owner)->status);
        $this->assertNotNull(Community::find($community->id));
    }

    public function test_moderator_cannot_ban_themselves(): void
    {
        [$community, $owner, $moderator] = $this->makeModeratedCommunity();

        $this->actingAsToken($moderator)
            ->postJson('/api/communities/'.$community->id.'/members/'.$moderator->id.'/ban')
            ->assertStatus(422);

        $this->assertSame('active', $this->communityMember($community, $moderator)->status);
    }

    public function test_moderator_cannot_ban_admin_but_can_ban_member(): void
    {
        [$community, $owner, $moderator, $admin, $member] = $this->makeModeratedCommunity();

        $this->actingAsToken($moderator)
            ->postJson('/api/communities/'.$community->id.'/members/'.$admin->id.'/ban')
            ->assertForbidden();
        $this->assertSame('active', $this->communityMember($community, $admin)->status);

        $this->actingAsToken($moderator)
            ->postJson('/api/communities/'.$community->id.'/members/'.$member->id.'/ban')
            ->assertOk();
        $this->assertSame('banned', $this->communityMember($community, $member)->status);
    }

    public function test_owner_can_ban_and_unban_moderator(): void
    {
        [$community, $owner, $moderator] = $this->makeModeratedCommunity();

        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/'.$moderator->id.'/ban')
            ->assertOk();
        $this->assertSame('banned', $this->communityMember($community, $moderator)->status);

        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/'.$moderator->id.'/unban')
            ->assertOk();
        $this->assertSame('left', $this->communityMember($community, $moderator)->status);
    }

    public function test_plain_member_cannot_ban_anyone(): void
    {
        [$community, $owner, $moderator, $admin, $member] = $this->makeModeratedCommunity();

        $this->actingAsToken($member)
            ->postJson('/api/communities/'.$community->id.'/members/'.$moderator->id.'/ban')
            ->assertForbidden();
    }

    public function test_owner_role_cannot_be_rewritten_via_update_role(): void
    {
        [$community, $owner] = $this->makeModeratedCommunity();

        $this->actingAsToken($owner)
            ->patchJson('/api/communities/'.$community->id.'/members/'.$owner->id, ['role' => 'member'])
            ->assertForbidden();

        $this->assertSame('owner', $this->communityMember($community, $owner)->role);
        $this->assertSame($owner->id, (int) $community->fresh()->owner_id);
    }

    // ---------------------------------------------------------------
    // F-06 — Blocked users in group conversations
    // ---------------------------------------------------------------

    public function test_blocked_user_cannot_be_added_to_group_by_blocker(): void
    {
        $blocker = $this->makeUser(['name' => 'Blocker']);
        $blocked = $this->makeUser(['name' => 'Blocked']);
        $this->block($blocker, $blocked);

        $groupId = $this->actingAsToken($blocker)->postJson('/api/conversations/group', [
            'name' => 'Grup',
            'member_ids' => [],
        ])->assertCreated()->json('data.id');

        $this->actingAsToken($blocker)->postJson('/api/conversations/'.$groupId.'/members', [
            'user_ids' => [$blocked->id],
        ])->assertForbidden();

        $this->assertDatabaseMissing('conversation_members', [
            'conversation_id' => $groupId,
            'user_id' => $blocked->id,
        ]);
    }

    public function test_user_who_blocked_actor_cannot_be_added_either(): void
    {
        $actor = $this->makeUser(['name' => 'Actor']);
        $other = $this->makeUser(['name' => 'Other']);
        $this->block($other, $actor);

        $groupId = $this->actingAsToken($actor)->postJson('/api/conversations/group', [
            'name' => 'Grup',
            'member_ids' => [],
        ])->assertCreated()->json('data.id');

        $this->actingAsToken($actor)->postJson('/api/conversations/'.$groupId.'/members', [
            'user_ids' => [$other->id],
        ])->assertForbidden();
    }

    public function test_non_blocked_user_can_still_be_added_to_group(): void
    {
        $actor = $this->makeUser(['name' => 'Actor']);
        $friend = $this->makeUser(['name' => 'Friend']);

        $groupId = $this->actingAsToken($actor)->postJson('/api/conversations/group', [
            'name' => 'Grup',
            'member_ids' => [],
        ])->assertCreated()->json('data.id');

        $this->actingAsToken($actor)->postJson('/api/conversations/'.$groupId.'/members', [
            'user_ids' => [$friend->id],
        ])->assertCreated();

        $this->assertDatabaseHas('conversation_members', [
            'conversation_id' => $groupId,
            'user_id' => $friend->id,
        ]);
    }

    public function test_group_creation_rejects_blocked_initial_member(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $blocked = $this->makeUser(['name' => 'Blocked']);
        $this->block($owner, $blocked);

        $this->actingAsToken($owner)->postJson('/api/conversations/group', [
            'name' => 'Grup terlarang',
            'member_ids' => [$blocked->id],
        ])->assertForbidden();

        $this->assertDatabaseMissing('conversations', [
            'name' => 'Grup terlarang',
            'type' => 'group',
        ]);
    }

    public function test_existing_group_member_is_not_removed_when_a_block_is_created(): void
    {
        $actor = $this->makeUser(['name' => 'Actor']);
        $member = $this->makeUser(['name' => 'Member']);

        $groupId = $this->actingAsToken($actor)->postJson('/api/conversations/group', [
            'name' => 'Grup',
            'member_ids' => [$member->id],
        ])->assertCreated()->json('data.id');

        $this->block($actor, $member);

        // Existing memberships are not silently deleted by a new block.
        $this->assertDatabaseHas('conversation_members', [
            'conversation_id' => $groupId,
            'user_id' => $member->id,
            'left_at' => null,
        ]);
    }

    public function test_community_join_does_not_sync_blocked_user_into_conversation(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $blocked = $this->makeUser(['name' => 'Blocked']);
        $community = $this->makeCommunity($owner);
        $this->block($owner, $blocked);

        $this->actingAsToken($blocked)->postJson('/api/communities/'.$community->id.'/join')->assertOk();

        $conversationId = Conversation::query()->where('community_id', $community->id)->value('id');
        $this->assertNotNull($conversationId);
        $this->assertDatabaseMissing('conversation_members', [
            'conversation_id' => $conversationId,
            'user_id' => $blocked->id,
            'left_at' => null,
        ]);
    }

    // ---------------------------------------------------------------
    // F-04 — Revoke-all tokens
    // ---------------------------------------------------------------

    public function test_logout_all_revokes_all_own_tokens_but_not_other_users(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser();
        $tokenA = $user->createToken('device-a')->plainTextToken;
        $tokenB = $user->createToken('device-b')->plainTextToken;
        $otherToken = $other->createToken('other-device')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$tokenA)
            ->postJson('/api/logout-all')
            ->assertOk();

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer '.$tokenA)->getJson('/api/user')->assertUnauthorized();
        $this->withHeader('Authorization', 'Bearer '.$tokenB)->getJson('/api/user')->assertUnauthorized();

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer '.$otherToken)->getJson('/api/user')->assertOk();

        $this->assertSame(0, $user->fresh()->tokens()->count());
        $this->assertSame(1, $other->fresh()->tokens()->count());
    }

    public function test_logout_all_requires_authentication(): void
    {
        $this->postJson('/api/logout-all')->assertUnauthorized();
    }

    public function test_regular_logout_still_revokes_only_current_token(): void
    {
        $user = $this->makeUser();
        $tokenA = $user->createToken('device-a')->plainTextToken;
        $tokenB = $user->createToken('device-b')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$tokenA)->postJson('/api/logout')->assertOk();

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer '.$tokenA)->getJson('/api/user')->assertUnauthorized();
        $this->withHeader('Authorization', 'Bearer '.$tokenB)->getJson('/api/user')->assertOk();
    }

    // ---------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);
        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function makeCommunity(User $owner): Community
    {
        return app(CommunityService::class)->createCommunity($owner, [
            'name' => 'Komunitas '.$owner->id,
            'username' => 'komunitas'.$owner->id,
            'category' => 'umum',
            'privacy' => 'public',
        ]);
    }

    private function addCommunityMember(Community $community, User $user, string $role): void
    {
        CommunityMember::query()->updateOrInsert(
            ['community_id' => $community->id, 'user_id' => $user->id],
            [
                'role' => $role,
                'status' => 'active',
                'joined_at' => now(),
                'created_at' => now(),
                'updated_at' => now(),
            ],
        );
    }

    private function communityMember(Community $community, User $user): CommunityMember
    {
        return CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $user->id)
            ->firstOrFail();
    }

    /**
     * @return array{0: Community, 1: User, 2: User, 3: User, 4: User}
     */
    private function makeModeratedCommunity(): array
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $moderator = $this->makeUser(['name' => 'Moderator']);
        $admin = $this->makeUser(['name' => 'Admin']);
        $member = $this->makeUser(['name' => 'Member']);
        $community = $this->makeCommunity($owner);
        $this->addCommunityMember($community, $moderator, 'moderator');
        $this->addCommunityMember($community, $admin, 'admin');
        $this->addCommunityMember($community, $member, 'member');

        return [$community, $owner, $moderator, $admin, $member];
    }

    private function block(User $blocker, User $blocked): void
    {
        app(MatchingService::class)->block($blocker, $blocked, null);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
