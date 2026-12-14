<?php

namespace Tests\Feature;

use App\Models\Like;
use App\Models\MatchModel;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class PassFavoriteBlockApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_social_endpoints_require_authentication(): void
    {
        $this->postJson('/api/passes', [])->assertUnauthorized();
        $this->getJson('/api/favorites')->assertUnauthorized();
        $this->postJson('/api/favorites', [])->assertUnauthorized();
        $this->getJson('/api/blocked-users')->assertUnauthorized();
        $this->postJson('/api/blocked-users', [])->assertUnauthorized();
    }

    public function test_user_can_pass_and_the_passed_user_disappears_from_discover(): void
    {
        $viewer = $this->makeUser();
        $passed = $this->makeUser(['nickname' => 'Passed User']);

        $response = $this->actingAsToken($viewer)->postJson('/api/passes', [
            'user_id' => $passed->id,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.user_id', $passed->id);

        $this->assertDatabaseHas('passes', [
            'user_id' => $viewer->id,
            'passed_user_id' => $passed->id,
        ]);

        $this->actingAsToken($viewer)->postJson('/api/passes', [
            'user_id' => $passed->id,
        ])->assertOk();

        $this->assertDatabaseCount('passes', 1);

        $this->actingAsToken($viewer)->getJson('/api/discover')
            ->assertOk()
            ->assertJsonMissing(['user_id' => $passed->id]);
    }

    public function test_user_cannot_pass_themselves(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->postJson('/api/passes', ['user_id' => $user->id])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id']);
    }

    public function test_user_can_manage_favorites(): void
    {
        $viewer = $this->makeUser();
        $favorite = $this->makeUser(['nickname' => 'Favorite User']);

        $response = $this->actingAsToken($viewer)->postJson('/api/favorites', [
            'user_id' => $favorite->id,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.user_id', $favorite->id);

        $this->actingAsToken($viewer)->postJson('/api/favorites', [
            'user_id' => $favorite->id,
        ])->assertOk();

        $this->assertDatabaseCount('favorites', 1);

        $this->actingAsToken($viewer)->getJson('/api/favorites')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $favorite->id)
            ->assertJsonPath('data.0.user.nickname', 'Favorite User');

        $this->actingAsToken($viewer)->deleteJson('/api/favorites/'.$favorite->id)
            ->assertOk();

        $this->assertDatabaseCount('favorites', 0);

        $this->actingAsToken($viewer)->getJson('/api/favorites')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_user_cannot_favorite_themselves(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->postJson('/api/favorites', ['user_id' => $user->id])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id']);
    }

    public function test_blocking_stops_interactions_both_ways_and_hides_profiles(): void
    {
        $viewer = $this->makeUser();
        $blocked = $this->makeUser(['nickname' => 'Blocked User']);

        $response = $this->actingAsToken($viewer)->postJson('/api/blocked-users', [
            'user_id' => $blocked->id,
            'reason' => 'Spam',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.user_id', $blocked->id)
            ->assertJsonPath('data.user.nickname', 'Blocked User');

        $this->assertArrayNotHasKey('email', $response->json('data.user'));

        $this->assertDatabaseHas('blocked_users', [
            'blocker_id' => $viewer->id,
            'blocked_id' => $blocked->id,
            'reason' => 'Spam',
        ]);

        $this->actingAsToken($viewer)->postJson('/api/blocked-users', [
            'user_id' => $blocked->id,
        ])->assertOk();

        $this->assertDatabaseCount('blocked_users', 1);

        $this->actingAsToken($viewer)->getJson('/api/blocked-users')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user.nickname', 'Blocked User');

        $this->actingAsToken($viewer)->getJson('/api/discover')
            ->assertOk()
            ->assertJsonMissing(['user_id' => $blocked->id]);

        $this->actingAsToken($blocked)->getJson('/api/discover')
            ->assertOk()
            ->assertJsonMissing(['user_id' => $viewer->id]);

        $this->actingAsToken($viewer)->postJson('/api/likes', ['user_id' => $blocked->id])
            ->assertForbidden();

        $this->actingAsToken($blocked)->postJson('/api/likes', ['user_id' => $viewer->id])
            ->assertForbidden();

        $this->actingAsToken($viewer)->postJson('/api/passes', ['user_id' => $blocked->id])
            ->assertForbidden();

        $this->actingAsToken($viewer)->postJson('/api/favorites', ['user_id' => $blocked->id])
            ->assertForbidden();

        $this->actingAsToken($viewer)->deleteJson('/api/blocked-users/'.$blocked->id)
            ->assertOk();

        $this->assertDatabaseCount('blocked_users', 0);

        $this->actingAsToken($viewer)->getJson('/api/discover')
            ->assertOk()
            ->assertJsonFragment(['user_id' => $blocked->id]);
    }

    public function test_blocking_deactivates_an_existing_match_and_withdraws_likes(): void
    {
        $viewer = $this->makeUser();
        $blocked = $this->makeUser();

        $this->createMutualMatch($viewer, $blocked);

        $match = MatchModel::firstOrFail();

        $this->assertSame(2, Like::whereNull('withdrawn_at')->count());

        $this->actingAsToken($viewer)->postJson('/api/blocked-users', [
            'user_id' => $blocked->id,
        ])->assertCreated();

        $match->refresh();

        $this->assertSame('unmatched', $match->status);
        $this->assertSame($viewer->id, $match->unmatched_by);
        $this->assertNotNull($match->unmatched_at);
        $this->assertSame(0, Like::whereNull('withdrawn_at')->count());

        $this->actingAsToken($viewer)->getJson('/api/matches')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        $this->actingAsToken($blocked)->getJson('/api/matches')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_user_cannot_block_themselves(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->postJson('/api/blocked-users', ['user_id' => $user->id])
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

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
