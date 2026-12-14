<?php

namespace Tests\Feature;

use App\Models\Community;
use App\Models\CommunityMember;
use App\Models\Conversation;
use App\Models\User;
use App\Services\CommunityService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CommunityApprovalTest extends TestCase
{
    use RefreshDatabase;

    public function test_private_join_creates_pending_without_conversation_access(): void
    {
        [$community, $owner, $requester] = $this->makePrivateCommunityWithRequester();

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')
            ->assertOk()
            ->assertJsonPath('status', 'pending');

        $this->assertSame('pending', $this->memberStatus($community, $requester));

        // Pending members cannot view the private community or its posts,
        // and are not synced into the community conversation.
        $this->actingAsToken($requester)->getJson('/api/communities/'.$community->id)->assertForbidden();
        $this->actingAsToken($requester)->getJson('/api/communities/'.$community->id.'/posts')->assertForbidden();
        $this->assertNotInConversation($community, $requester);
    }

    public function test_duplicate_pending_join_request_is_idempotent(): void
    {
        [$community, $owner, $requester] = $this->makePrivateCommunityWithRequester();

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')->assertOk();
        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')
            ->assertOk()
            ->assertJsonPath('status', 'pending');

        $this->assertSame(1, CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $requester->id)
            ->count());
    }

    public function test_moderator_can_approve_pending_request(): void
    {
        [$community, $owner, $requester, $moderator] = $this->makePrivateCommunityWithRequester(withModerator: true);

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')->assertOk();

        $this->actingAsToken($moderator)
            ->postJson('/api/communities/'.$community->id.'/members/'.$requester->id.'/approve')
            ->assertOk();

        $this->assertSame('active', $this->memberStatus($community, $requester));
        $this->assertInConversation($community, $requester);
        $this->actingAsToken($requester)->getJson('/api/communities/'.$community->id)->assertOk();
    }

    public function test_admin_can_approve_and_owner_can_reject(): void
    {
        [$community, $owner, $requester, $moderator, $admin] = $this->makePrivateCommunityWithRequester(withModerator: true, withAdmin: true);

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')->assertOk();
        $this->actingAsToken($admin)
            ->postJson('/api/communities/'.$community->id.'/members/'.$requester->id.'/approve')
            ->assertOk();
        $this->assertSame('active', $this->memberStatus($community, $requester));

        // A second requester can be rejected by the owner and may re-request.
        $second = $this->makeUser(['name' => 'Second']);
        $this->actingAsToken($second)->postJson('/api/communities/'.$community->id.'/join')->assertOk();
        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/'.$second->id.'/reject')
            ->assertOk();
        $this->assertSame('left', $this->memberStatus($community, $second));
        $this->assertNotInConversation($community, $second);

        $this->actingAsToken($second)->postJson('/api/communities/'.$community->id.'/join')
            ->assertOk()
            ->assertJsonPath('status', 'pending');
    }

    public function test_plain_member_and_pending_user_cannot_approve(): void
    {
        [$community, $owner, $requester, $moderator] = $this->makePrivateCommunityWithRequester(withModerator: true);
        $plain = $this->makeUser(['name' => 'Plain']);
        $this->addMember($community, $plain, 'member', 'active');

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')->assertOk();

        $this->actingAsToken($plain)
            ->postJson('/api/communities/'.$community->id.'/members/'.$requester->id.'/approve')
            ->assertForbidden();
        $this->actingAsToken($requester)
            ->postJson('/api/communities/'.$community->id.'/members/'.$requester->id.'/approve')
            ->assertForbidden();

        $this->assertSame('pending', $this->memberStatus($community, $requester));
    }

    public function test_approve_and_reject_require_a_pending_request(): void
    {
        [$community, $owner, $requester] = $this->makePrivateCommunityWithRequester();
        $active = $this->makeUser(['name' => 'Active']);
        $this->addMember($community, $active, 'member', 'active');

        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/'.$active->id.'/approve')
            ->assertNotFound();
        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/'.$active->id.'/reject')
            ->assertNotFound();
        $this->actingAsToken($owner)
            ->postJson('/api/communities/'.$community->id.'/members/999999/approve')
            ->assertNotFound();
    }

    public function test_banned_user_cannot_request_to_join_again(): void
    {
        [$community, $owner, $requester] = $this->makePrivateCommunityWithRequester();
        $this->addMember($community, $requester, 'member', 'banned');

        $this->actingAsToken($requester)->postJson('/api/communities/'.$community->id.'/join')
            ->assertForbidden();

        $this->assertSame('banned', $this->memberStatus($community, $requester));
    }

    public function test_public_join_still_activates_immediately(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $joiner = $this->makeUser(['name' => 'Joiner']);
        $community = app(CommunityService::class)->createCommunity($owner, [
            'name' => 'Publik',
            'username' => 'publik'.$owner->id,
            'category' => 'umum',
            'privacy' => 'public',
        ]);

        $this->actingAsToken($joiner)->postJson('/api/communities/'.$community->id.'/join')
            ->assertOk()
            ->assertJsonPath('status', 'active');

        $this->assertSame('active', $this->memberStatus($community, $joiner));
        $this->assertInConversation($community, $joiner);
    }

    /**
     * @return array<int, mixed>
     */
    private function makePrivateCommunityWithRequester(bool $withModerator = false, bool $withAdmin = false): array
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $requester = $this->makeUser(['name' => 'Requester']);
        $community = app(CommunityService::class)->createCommunity($owner, [
            'name' => 'Privat '.$owner->id,
            'username' => 'privat'.$owner->id,
            'category' => 'umum',
            'privacy' => 'private',
        ]);

        $result = [$community, $owner, $requester];

        if ($withModerator) {
            $moderator = $this->makeUser(['name' => 'Moderator']);
            $this->addMember($community, $moderator, 'moderator', 'active');
            $result[] = $moderator;
        }

        if ($withAdmin) {
            $admin = $this->makeUser(['name' => 'Admin']);
            $this->addMember($community, $admin, 'admin', 'active');
            $result[] = $admin;
        }

        return $result;
    }

    private function addMember(Community $community, User $user, string $role, string $status): void
    {
        CommunityMember::query()->updateOrInsert(
            ['community_id' => $community->id, 'user_id' => $user->id],
            [
                'role' => $role,
                'status' => $status,
                'joined_at' => now(),
                'created_at' => now(),
                'updated_at' => now(),
            ],
        );
    }

    private function memberStatus(Community $community, User $user): string
    {
        return CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $user->id)
            ->value('status');
    }

    private function assertInConversation(Community $community, User $user): void
    {
        $conversationId = Conversation::query()->where('community_id', $community->id)->value('id');
        $this->assertDatabaseHas('conversation_members', [
            'conversation_id' => $conversationId,
            'user_id' => $user->id,
            'left_at' => null,
        ]);
    }

    private function assertNotInConversation(Community $community, User $user): void
    {
        $conversationId = Conversation::query()->where('community_id', $community->id)->value('id');
        $this->assertDatabaseMissing('conversation_members', [
            'conversation_id' => $conversationId,
            'user_id' => $user->id,
            'left_at' => null,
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

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
