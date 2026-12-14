<?php

namespace Tests\Feature;

use App\Models\Community;
use App\Models\CommunityMember;
use App\Models\Notification;
use App\Models\User;
use App\Services\CommunityService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class NotificationCommunityCoverageTest extends TestCase
{
    use RefreshDatabase;

    public function test_duplicate_like_does_not_create_duplicate_notification(): void
    {
        $sender = $this->makeUser(['name' => 'Sender']);
        $receiver = $this->makeUser(['name' => 'Receiver']);

        $this->actingAsToken($sender)->postJson('/api/likes', ['user_id' => $receiver->id])->assertCreated();
        $this->actingAsToken($sender)->postJson('/api/likes', ['user_id' => $receiver->id])->assertOk();

        $this->assertSame(1, Notification::query()
            ->where('user_id', $receiver->id)
            ->where('type', 'like')
            ->count());
    }

    public function test_mutual_like_creates_match_notifications_once(): void
    {
        $a = $this->makeUser(['name' => 'A']);
        $b = $this->makeUser(['name' => 'B']);

        $this->actingAsToken($a)->postJson('/api/likes', ['user_id' => $b->id])->assertCreated();
        $this->actingAsToken($b)->postJson('/api/likes', ['user_id' => $a->id])
            ->assertCreated()
            ->assertJsonPath('matched', true);
        // Repeating the mutual like must not re-notify.
        $this->actingAsToken($b)->postJson('/api/likes', ['user_id' => $a->id])->assertOk();

        $this->assertSame(1, Notification::query()->where('user_id', $a->id)->where('type', 'match')->count());
        $this->assertSame(1, Notification::query()->where('user_id', $b->id)->where('type', 'match')->count());
        $this->assertSame(1, Notification::query()->where('user_id', $b->id)->where('type', 'like')->count());
    }

    public function test_message_notification_respects_recipient_notify_messages_setting(): void
    {
        $sender = $this->makeUser(['name' => 'Sender']);
        $recipient = $this->makeUser(['name' => 'Recipient']);
        $recipient->settings()->create(['allow_messages' => 'everyone', 'notify_messages' => false]);

        $conversationId = $this->actingAsToken($sender)
            ->postJson('/api/conversations/direct', ['user_id' => $recipient->id])
            ->assertSuccessful()
            ->json('data.id');

        $this->actingAsToken($sender)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Halo',
        ])->assertCreated();

        $this->assertSame(0, Notification::query()
            ->where('user_id', $recipient->id)
            ->where('type', 'message')
            ->count());
    }

    public function test_reactions_are_idempotent_and_replaceable(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);
        $community = $this->makeCommunity($owner);
        $this->addMember($community, $member, 'member');

        $postId = $this->actingAsToken($member)->postJson('/api/communities/'.$community->id.'/posts', [
            'title' => 'Post',
            'body' => 'Isi',
        ])->assertCreated()->json('data.id');

        $this->actingAsToken($member)->postJson('/api/community-posts/'.$postId.'/reactions', ['reaction' => 'like'])
            ->assertOk();
        $this->actingAsToken($member)->postJson('/api/community-posts/'.$postId.'/reactions', ['reaction' => 'like'])
            ->assertOk();
        $this->assertSame(1, $this->reactionCount($postId, $member));

        $this->actingAsToken($member)->postJson('/api/community-posts/'.$postId.'/reactions', ['reaction' => 'love'])
            ->assertOk();
        $this->assertSame(1, $this->reactionCount($postId, $member));
        $this->assertSame('love', DB::table('community_post_reactions')
            ->where('post_id', $postId)->where('user_id', $member->id)->value('reaction'));

        $this->actingAsToken($member)->deleteJson('/api/community-posts/'.$postId.'/reactions')->assertOk();
        $this->assertSame(0, $this->reactionCount($postId, $member));
    }

    public function test_author_can_soft_delete_own_post_and_it_leaves_the_index(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $member = $this->makeUser(['name' => 'Member']);
        $community = $this->makeCommunity($owner);
        $this->addMember($community, $member, 'member');

        $postId = $this->actingAsToken($member)->postJson('/api/communities/'.$community->id.'/posts', [
            'title' => 'Akan dihapus',
            'body' => 'Isi',
        ])->assertCreated()->json('data.id');

        $this->actingAsToken($member)->deleteJson('/api/community-posts/'.$postId)->assertOk();

        $this->actingAsToken($owner)->getJson('/api/communities/'.$community->id.'/posts')
            ->assertOk()
            ->assertJsonCount(0, 'data');
        $this->assertSoftDeleted('community_posts', ['id' => $postId]);
    }

    public function test_owner_can_soft_delete_community(): void
    {
        $owner = $this->makeUser(['name' => 'Owner']);
        $community = $this->makeCommunity($owner);

        $this->actingAsToken($owner)->deleteJson('/api/communities/'.$community->id)->assertOk();

        $this->actingAsToken($owner)->getJson('/api/communities/'.$community->id)->assertNotFound();
        $this->assertSoftDeleted('communities', ['id' => $community->id]);
    }

    private function reactionCount(int $postId, User $user): int
    {
        return DB::table('community_post_reactions')
            ->where('post_id', $postId)
            ->where('user_id', $user->id)
            ->count();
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

    private function addMember(Community $community, User $user, string $role): void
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
