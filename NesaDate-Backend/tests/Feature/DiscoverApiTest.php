<?php

namespace Tests\Feature;

use App\Models\BlockedUser;
use App\Models\MatchModel;
use App\Models\Pass;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DiscoverApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_discover_requires_authentication(): void
    {
        $this->getJson('/api/discover')->assertUnauthorized();
    }

    public function test_discover_only_returns_eligible_profiles(): void
    {
        $viewer = $this->makeUser(['connection_preference' => 'everyone']);
        $eligible = $this->makeUser(['nickname' => 'Eligible']);
        $this->makeUser(['nickname' => 'Incomplete', 'profile_completed_at' => null]);
        $this->makeUser(['nickname' => 'Hidden', 'is_discoverable' => false]);
        $this->makeUser([], ['is_active' => false]);

        $response = $this->actingAsToken($viewer)->getJson('/api/discover');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $eligible->id)
            ->assertJsonPath('data.0.nickname', 'Eligible')
            ->assertJsonMissing(['user_id' => $viewer->id]);

        $this->assertArrayNotHasKey('email', $response->json('data.0'));
        $this->assertArrayNotHasKey('password', $response->json('data.0'));
    }

    public function test_discover_applies_the_viewers_gender_preference(): void
    {
        $viewer = $this->makeUser([
            'gender' => 'male',
            'connection_preference' => 'female',
        ]);

        $wanted = $this->makeUser([
            'nickname' => 'Wanted',
            'gender' => 'female',
            'connection_preference' => 'male',
        ]);

        $this->makeUser([
            'nickname' => 'Wrong Gender',
            'gender' => 'male',
            'connection_preference' => 'everyone',
        ]);

        $response = $this->actingAsToken($viewer)->getJson('/api/discover');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $wanted->id);
    }

    public function test_discover_respects_the_candidates_preference_both_ways(): void
    {
        $viewer = $this->makeUser([
            'gender' => 'male',
            'connection_preference' => 'everyone',
        ]);

        $wanted = $this->makeUser([
            'nickname' => 'Wanted',
            'gender' => 'female',
            'connection_preference' => 'male',
        ]);

        $this->makeUser([
            'nickname' => 'Not Interested',
            'gender' => 'female',
            'connection_preference' => 'female',
        ]);

        $response = $this->actingAsToken($viewer)->getJson('/api/discover');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $wanted->id);
    }

    public function test_discover_excludes_passed_blocked_and_matched_users(): void
    {
        $viewer = $this->makeUser();
        $eligible = $this->makeUser(['nickname' => 'Eligible']);
        $passed = $this->makeUser(['nickname' => 'Passed']);
        $blocked = $this->makeUser(['nickname' => 'Blocked']);
        $blockedViewer = $this->makeUser(['nickname' => 'Blocked Viewer']);
        $matched = $this->makeUser(['nickname' => 'Matched']);

        Pass::create([
            'user_id' => $viewer->id,
            'passed_user_id' => $passed->id,
        ]);

        BlockedUser::create([
            'blocker_id' => $viewer->id,
            'blocked_id' => $blocked->id,
        ]);

        BlockedUser::create([
            'blocker_id' => $blockedViewer->id,
            'blocked_id' => $viewer->id,
        ]);

        MatchModel::create([
            'user_low_id' => min($viewer->id, $matched->id),
            'user_high_id' => max($viewer->id, $matched->id),
            'status' => 'active',
            'matched_at' => now(),
        ]);

        $response = $this->actingAsToken($viewer)->getJson('/api/discover');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user_id', $eligible->id);
    }

    public function test_discover_is_paginated(): void
    {
        $viewer = $this->makeUser();

        foreach (range(1, 3) as $index) {
            $this->makeUser(['nickname' => 'Candidate '.$index]);
        }

        $response = $this->actingAsToken($viewer)->getJson('/api/discover?per_page=2');

        $response->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('meta.per_page', 2)
            ->assertJsonPath('meta.total', 3)
            ->assertJsonPath('meta.current_page', 1);
    }

    /**
     * @param  array<string, mixed>  $profile
     * @param  array<string, mixed>  $userAttributes
     */
    private function makeUser(array $profile = [], array $userAttributes = []): User
    {
        $user = User::factory()->create($userAttributes);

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
