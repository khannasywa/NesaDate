<?php

namespace Tests\Feature;

use App\Models\Like;
use App\Models\MatchModel;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class LikeMatchApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_like_and_match_endpoints_require_authentication(): void
    {
        $this->postJson('/api/likes', [])->assertUnauthorized();
        $this->getJson('/api/likes/sent')->assertUnauthorized();
        $this->getJson('/api/likes/received')->assertUnauthorized();
        $this->getJson('/api/matches')->assertUnauthorized();
    }

    public function test_user_can_like_another_user(): void
    {
        $sender = $this->makeUser();
        $receiver = $this->makeUser();

        $response = $this->like($sender, $receiver);

        $response->assertCreated()
            ->assertJsonPath('matched', false)
            ->assertJsonPath('data.user_id', $receiver->id);

        $this->assertDatabaseHas('likes', [
            'sender_id' => $sender->id,
            'receiver_id' => $receiver->id,
            'withdrawn_at' => null,
        ]);
        $this->assertDatabaseCount('matches', 0);

        $this->actingAsToken($sender)->getJson('/api/likes/sent')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $receiver->id);

        $this->actingAsToken($receiver)->getJson('/api/likes/received')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $sender->id)
            ->assertJsonPath('data.0.liked_back', false);
    }

    public function test_duplicate_like_is_idempotent(): void
    {
        $sender = $this->makeUser();
        $receiver = $this->makeUser();

        $this->like($sender, $receiver)->assertCreated();
        $this->like($sender, $receiver)->assertOk()->assertJsonPath('matched', false);

        $this->assertDatabaseCount('likes', 1);
        $this->assertDatabaseCount('matches', 0);
    }

    public function test_mutual_like_creates_one_canonical_match(): void
    {
        $first = $this->makeUser();
        $second = $this->makeUser();

        $this->like($first, $second)->assertCreated();

        $response = $this->like($second, $first);

        $response->assertCreated()
            ->assertJsonPath('matched', true)
            ->assertJsonStructure([
                'match' => ['id', 'status', 'other_user' => ['user_id', 'nickname']],
            ]);

        $match = MatchModel::firstOrFail();

        $this->assertSame(min($first->id, $second->id), $match->user_low_id);
        $this->assertSame(max($first->id, $second->id), $match->user_high_id);
        $this->assertSame('active', $match->status);

        $this->like($second, $first)
            ->assertOk()
            ->assertJsonPath('matched', true)
            ->assertJsonPath('match.id', $match->id);

        $this->assertDatabaseCount('matches', 1);
    }

    public function test_user_can_list_active_matches_without_private_data(): void
    {
        $first = $this->makeUser();
        $second = $this->makeUser(['nickname' => 'Matched User']);

        $this->createMutualMatch($first, $second);

        $response = $this->actingAsToken($first)->getJson('/api/matches');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.status', 'active')
            ->assertJsonPath('data.0.other_user.user_id', $second->id)
            ->assertJsonPath('data.0.other_user.nickname', 'Matched User');

        $this->assertArrayNotHasKey('email', $response->json('data.0.other_user'));
    }

    public function test_unmatch_withdraws_likes_and_rematch_reuses_the_same_row(): void
    {
        $first = $this->makeUser();
        $second = $this->makeUser();

        $this->createMutualMatch($first, $second);

        $match = MatchModel::firstOrFail();

        $this->actingAsToken($first)->deleteJson('/api/matches/'.$match->id)
            ->assertOk()
            ->assertJsonPath('data.status', 'unmatched')
            ->assertJsonPath('data.unmatched_by', $first->id);

        $match->refresh();

        $this->assertSame('unmatched', $match->status);
        $this->assertNotNull($match->unmatched_at);
        $this->assertSame($first->id, $match->unmatched_by);
        $this->assertSame(2, Like::whereNotNull('withdrawn_at')->count());

        $this->actingAsToken($first)->getJson('/api/matches')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        $this->like($first, $second)->assertOk()->assertJsonPath('matched', false);

        $this->like($second, $first)
            ->assertOk()
            ->assertJsonPath('matched', true)
            ->assertJsonPath('match.id', $match->id);

        $match->refresh();

        $this->assertSame('active', $match->status);
        $this->assertNull($match->unmatched_at);
        $this->assertNull($match->unmatched_by);
        $this->assertDatabaseCount('matches', 1);
    }

    public function test_user_cannot_unmatch_a_pair_they_do_not_belong_to(): void
    {
        $first = $this->makeUser();
        $second = $this->makeUser();
        $outsider = $this->makeUser();

        $this->createMutualMatch($first, $second);

        $match = MatchModel::firstOrFail();

        $this->actingAsToken($outsider)
            ->deleteJson('/api/matches/'.$match->id)
            ->assertForbidden();

        $this->assertSame('active', $match->fresh()->status);
    }

    public function test_user_cannot_like_themselves_or_an_unknown_user(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->postJson('/api/likes', ['user_id' => $user->id])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id']);

        $this->actingAsToken($user)->postJson('/api/likes', ['user_id' => 999999])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id']);
    }

    private function createMutualMatch(User $first, User $second): void
    {
        $this->like($first, $second)->assertCreated();
        $this->like($second, $first)->assertCreated();
    }

    private function like(User $sender, User $receiver): TestResponse
    {
        return $this->actingAsToken($sender)->postJson('/api/likes', [
            'user_id' => $receiver->id,
        ]);
    }

    /**
     * @param  array<string, mixed>  $profile
     */
    private function makeUser(array $profile = []): User
    {
        $user = User::factory()->create();

        $user->profile()->create(array_merge([
            'nickname' => 'User '.$user->id,
            'age' => 20,
            'gender' => 'male',
            'connection_preference' => 'everyone',
            'profile_completed_at' => now(),
            'is_discoverable' => true,
        ], $profile));

        return $user;
    }

    public function test_sent_like_hides_profile_when_receiver_private(): void
    {
        $sender = $this->makeUser();
        $receiver = $this->makeUser(['nickname' => 'HiddenUser']);
        $receiver->settings()->updateOrCreate(['user_id' => $receiver->id], ['profile_visibility' => 'private']);

        $this->like($sender, $receiver)->assertCreated();

        $res = $this->actingAsToken($sender)->getJson('/api/likes/sent');
        $res->assertOk();
        $res->assertJsonPath('data.0.user.profile_hidden', true);
        $res->assertJsonPath('data.0.user.nickname', null);
    }

    public function test_received_like_hides_sender_profile_when_sender_private(): void
    {
        $sender = $this->makeUser(['nickname' => 'HiddenSender']);
        $receiver = $this->makeUser();
        $sender->settings()->updateOrCreate(['user_id' => $sender->id], ['profile_visibility' => 'private']);

        $this->like($sender, $receiver)->assertCreated();

        $res = $this->actingAsToken($receiver)->getJson('/api/likes/received');
        $res->assertOk();
        $res->assertJsonPath('data.0.user.profile_hidden', true);
        $res->assertJsonPath('data.0.user.nickname', null);
    }

    public function test_matches_hide_other_profile_when_other_private(): void
    {
        $first = $this->makeUser(['nickname' => 'FirstUser']);
        $second = $this->makeUser(['nickname' => 'SecondUser']);
        $second->settings()->updateOrCreate(['user_id' => $second->id], ['profile_visibility' => 'private']);

        $this->createMutualMatch($first, $second);

        $res = $this->actingAsToken($first)->getJson('/api/matches');
        $res->assertOk();
        $res->assertJsonPath('data.0.other_user.profile_hidden', true);
        $res->assertJsonPath('data.0.other_user.nickname', null);
    }

    public function test_public_profile_visible_in_likes_sent(): void
    {
        $sender = $this->makeUser();
        $receiver = $this->makeUser(['nickname' => 'PubUser']);
        $receiver->settings()->updateOrCreate(['user_id' => $receiver->id], ['profile_visibility' => 'public']);

        $this->like($sender, $receiver)->assertCreated();

        $res = $this->actingAsToken($sender)->getJson('/api/likes/sent');
        $res->assertOk()->assertJsonPath('data.0.user.nickname', 'PubUser');
        $this->assertFalse((bool) ($res->json('data.0.user.profile_hidden') ?? false));
    }

    public function test_show_age_false_hides_age_in_public_profile(): void
    {
        $sender = $this->makeUser();
        $receiver = $this->makeUser(['nickname' => 'AgeUser', 'age' => 25]);
        $receiver->settings()->updateOrCreate(['user_id' => $receiver->id], ['profile_visibility' => 'public', 'show_age' => false]);

        $this->like($sender, $receiver)->assertCreated();

        $res = $this->actingAsToken($sender)->getJson('/api/likes/sent');
        $res->assertOk();
        $this->assertNull($res->json('data.0.user.age'));
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
