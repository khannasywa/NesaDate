<?php

namespace Tests\Feature;

use App\Models\Campus;
use App\Models\Interest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ProfileApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_profile_endpoints_require_authentication(): void
    {
        $this->getJson('/api/profile')->assertUnauthorized();
        $this->patchJson('/api/profile', [])->assertUnauthorized();
        $this->putJson('/api/profile/interests', ['interests' => []])->assertUnauthorized();
        $this->postJson('/api/onboarding/complete')->assertUnauthorized();
        $this->getJson('/api/campuses')->assertUnauthorized();
        $this->getJson('/api/interests')->assertUnauthorized();
    }

    public function test_user_can_view_own_profile(): void
    {
        $campus = $this->createCampus();
        $music = $this->createInterest('Music', 'music', 1);
        $sports = $this->createInterest('Sports', 'sports', 2);

        $user = $this->userWithProfile([
            'age' => 20,
            'gender' => 'female',
            'connection_preference' => 'everyone',
            'campus_id' => $campus->id,
        ]);

        $user->interests()->attach([$music->id, $sports->id]);

        $response = $this->withToken($this->tokenFor($user))->getJson('/api/profile');

        $response->assertOk()
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.email', $user->email)
            ->assertJsonPath('data.nickname', 'Test User')
            ->assertJsonPath('data.gender', 'female')
            ->assertJsonPath('data.gender_label', 'Girl')
            ->assertJsonPath('data.connection_preference', 'everyone')
            ->assertJsonPath('data.connection_preference_label', 'Both')
            ->assertJsonPath('data.campus.id', $campus->id)
            ->assertJsonCount(2, 'data.interests');
    }

    public function test_user_can_update_own_profile(): void
    {
        $campus = $this->createCampus();
        $user = $this->userWithProfile();

        $response = $this->withToken($this->tokenFor($user))->patchJson('/api/profile', [
            'nickname' => 'Updated Nick',
            'age' => 21,
            'gender' => 'male',
            'connection_preference' => 'female',
            'campus_id' => $campus->id,
            'faculty' => 'Fakultas Teknik',
            'study_program' => 'Informatika',
            'enrollment_year' => 2024,
            'bio' => 'Halo!',
            'city' => 'Surabaya',
            'province' => 'Jawa Timur',
            'is_discoverable' => false,
        ]);

        $response->assertOk()
            ->assertJsonPath('data.nickname', 'Updated Nick')
            ->assertJsonPath('data.campus.id', $campus->id);

        $this->assertDatabaseHas('profiles', [
            'user_id' => $user->id,
            'nickname' => 'Updated Nick',
            'gender' => 'male',
            'connection_preference' => 'female',
            'is_discoverable' => false,
        ]);
    }

    public function test_update_profile_maps_flutter_labels_to_database_values(): void
    {
        $user = $this->userWithProfile();
        $token = $this->tokenFor($user);

        $this->withToken($token)->patchJson('/api/profile', [
            'gender' => 'Boy',
            'connection_preference' => 'Both',
        ])->assertOk()
            ->assertJsonPath('data.gender', 'male')
            ->assertJsonPath('data.gender_label', 'Boy')
            ->assertJsonPath('data.connection_preference', 'everyone')
            ->assertJsonPath('data.connection_preference_label', 'Both');

        $this->assertDatabaseHas('profiles', [
            'user_id' => $user->id,
            'gender' => 'male',
            'connection_preference' => 'everyone',
        ]);

        $this->withToken($token)->patchJson('/api/profile', [
            'gender' => 'Girl',
            'connection_preference' => 'Everyone',
        ])->assertOk()
            ->assertJsonPath('data.gender', 'female')
            ->assertJsonPath('data.connection_preference', 'everyone');

        $this->assertDatabaseHas('profiles', [
            'user_id' => $user->id,
            'gender' => 'female',
        ]);
    }

    public function test_update_profile_validates_input(): void
    {
        $user = $this->userWithProfile();

        $response = $this->withToken($this->tokenFor($user))->patchJson('/api/profile', [
            'nickname' => str_repeat('a', 61),
            'age' => 0,
            'gender' => 'other',
            'connection_preference' => 'anyone',
            'campus_id' => 999999,
            'faculty' => str_repeat('a', 101),
            'study_program' => str_repeat('a', 101),
            'enrollment_year' => 1800,
            'bio' => str_repeat('a', 301),
            'city' => str_repeat('a', 101),
            'province' => str_repeat('a', 101),
        ]);

        $response->assertUnprocessable()->assertJsonValidationErrors([
            'nickname',
            'age',
            'gender',
            'connection_preference',
            'campus_id',
            'faculty',
            'study_program',
            'enrollment_year',
            'bio',
            'city',
            'province',
        ]);
    }

    public function test_user_cannot_update_another_users_profile(): void
    {
        $userA = $this->userWithProfile(['nickname' => 'User A']);
        $userB = $this->userWithProfile(['nickname' => 'User B']);

        $response = $this->withToken($this->tokenFor($userA))->patchJson('/api/profile', [
            'user_id' => $userB->id,
            'nickname' => 'A Updated',
        ]);

        $response->assertOk()
            ->assertJsonPath('data.user_id', $userA->id)
            ->assertJsonPath('data.nickname', 'A Updated');

        $this->assertDatabaseHas('profiles', [
            'user_id' => $userA->id,
            'nickname' => 'A Updated',
        ]);
        $this->assertDatabaseHas('profiles', [
            'user_id' => $userB->id,
            'nickname' => 'User B',
        ]);
    }

    public function test_user_can_list_only_active_campuses(): void
    {
        $active = $this->createCampus();
        $inactive = $this->createCampus([
            'name' => 'Unesa Kampus Lama',
            'slug' => 'unesa-kampus-lama',
            'is_active' => false,
        ]);

        $user = User::factory()->create();

        $response = $this->withToken($this->tokenFor($user))->getJson('/api/campuses');

        $response->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $active->id)
            ->assertJsonMissing(['id' => $inactive->id]);
    }

    public function test_user_can_list_only_active_interests_in_display_order(): void
    {
        $this->createInterest('Sports', 'sports', 2);
        $this->createInterest('Music', 'music', 1);
        $this->createInterest('Hidden', 'hidden', 0, false);

        $user = User::factory()->create();

        $response = $this->withToken($this->tokenFor($user))->getJson('/api/interests');

        $response->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.slug', 'music')
            ->assertJsonPath('data.1.slug', 'sports');
    }

    public function test_user_can_replace_their_interest_selection(): void
    {
        $music = $this->createInterest('Music', 'music', 1);
        $sports = $this->createInterest('Sports', 'sports', 2);
        $gaming = $this->createInterest('Gaming', 'gaming', 3);

        $user = $this->userWithProfile();
        $user->interests()->attach([$music->id, $sports->id]);

        $token = $this->tokenFor($user);

        $this->withToken($token)->putJson('/api/profile/interests', [
            'interests' => [$gaming->id],
        ])->assertOk()
            ->assertJsonCount(1, 'data.interests')
            ->assertJsonPath('data.interests.0.id', $gaming->id);

        $this->assertDatabaseMissing('user_interests', [
            'user_id' => $user->id,
            'interest_id' => $music->id,
        ]);
        $this->assertDatabaseHas('user_interests', [
            'user_id' => $user->id,
            'interest_id' => $gaming->id,
        ]);

        $this->withToken($token)->putJson('/api/profile/interests', [
            'interests' => [],
        ])->assertOk()
            ->assertJsonCount(0, 'data.interests');

        $this->assertDatabaseCount('user_interests', 0);
    }

    public function test_update_interests_rejects_unknown_or_inactive_interests(): void
    {
        $inactive = $this->createInterest('Hidden', 'hidden', 0, false);
        $user = $this->userWithProfile();
        $token = $this->tokenFor($user);

        $this->withToken($token)->putJson('/api/profile/interests', [
            'interests' => [999999],
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['interests.0']);

        $this->withToken($token)->putJson('/api/profile/interests', [
            'interests' => [$inactive->id],
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['interests.0']);
    }

    public function test_onboarding_completion_requires_a_complete_profile(): void
    {
        $user = $this->userWithProfile();

        $response = $this->withToken($this->tokenFor($user))
            ->postJson('/api/onboarding/complete');

        $response->assertUnprocessable()->assertJsonValidationErrors([
            'age',
            'gender',
            'campus_id',
            'faculty',
            'study_program',
            'enrollment_year',
            'interests',
        ]);

        $this->assertNull($user->profile()->first()->profile_completed_at);
    }

    public function test_user_can_complete_onboarding_and_it_is_idempotent(): void
    {
        $campus = $this->createCampus();
        $music = $this->createInterest('Music', 'music', 1);
        $sports = $this->createInterest('Sports', 'sports', 2);

        $user = $this->userWithProfile([
            'age' => 20,
            'gender' => 'male',
            'connection_preference' => 'everyone',
            'campus_id' => $campus->id,
            'faculty' => 'Fakultas Teknik',
            'study_program' => 'Informatika',
            'enrollment_year' => 2023,
        ]);

        $user->interests()->attach([$music->id, $sports->id]);

        $token = $this->tokenFor($user);

        $response = $this->withToken($token)->postJson('/api/onboarding/complete');

        $response->assertOk();
        $this->assertNotNull($response->json('data.profile_completed_at'));

        $completedAt = $user->profile()->first()->profile_completed_at;
        $this->assertNotNull($completedAt);

        $this->withToken($token)->postJson('/api/onboarding/complete')->assertOk();

        $this->assertTrue($completedAt->equalTo($user->profile()->first()->profile_completed_at));
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function userWithProfile(array $attributes = []): User
    {
        $user = User::factory()->create();

        $user->profile()->create(array_merge([
            'nickname' => 'Test User',
        ], $attributes));

        return $user;
    }

    private function tokenFor(User $user): string
    {
        return $user->createToken('auth-token')->plainTextToken;
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function createCampus(array $attributes = []): Campus
    {
        return Campus::create(array_merge([
            'name' => 'Unesa Kampus 1, Ketintang',
            'slug' => 'unesa-kampus-1-ketintang',
            'city' => 'Surabaya',
            'province' => 'Jawa Timur',
            'is_active' => true,
        ], $attributes));
    }

    private function createInterest(string $name, string $slug, int $sortOrder, bool $active = true): Interest
    {
        return Interest::create([
            'name' => $name,
            'slug' => $slug,
            'sort_order' => $sortOrder,
            'is_active' => $active,
        ]);
    }
}
