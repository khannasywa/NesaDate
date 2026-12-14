<?php

namespace Tests\Feature;

use App\Models\BlockedUser;
use App\Models\Campus;
use App\Models\MatchModel;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DiscoverPrivacyTest extends TestCase
{
    use RefreshDatabase;

    public function test_public_profile_is_discoverable_across_campuses(): void
    {
        $campusA = $this->makeCampus('A');
        $campusB = $this->makeCampus('B');
        $viewer = $this->makeUser(['campus_id' => $campusA->id]);
        $target = $this->makeUser(['campus_id' => $campusB->id], ['profile_visibility' => 'public']);

        $this->assertDiscoverIds($viewer, [$target->id]);
    }

    public function test_private_profile_never_appears_in_discover(): void
    {
        $viewer = $this->makeUser();
        $this->makeUser([], ['profile_visibility' => 'private']);
        $visible = $this->makeUser([], ['profile_visibility' => 'public']);

        $this->assertDiscoverIds($viewer, [$visible->id]);
    }

    public function test_campus_visibility_requires_the_same_campus_when_both_known(): void
    {
        $campusA = $this->makeCampus('A');
        $campusB = $this->makeCampus('B');
        $viewer = $this->makeUser(['campus_id' => $campusA->id]);
        $same = $this->makeUser(['campus_id' => $campusA->id], ['profile_visibility' => 'campus']);
        $this->makeUser(['campus_id' => $campusB->id], ['profile_visibility' => 'campus']);

        $this->assertDiscoverIds($viewer, [$same->id]);
    }

    public function test_missing_campus_id_is_hidden_unless_both_sides_are_missing(): void
    {
        $campusA = $this->makeCampus('A');

        // Viewer without campus: target without campus stays discoverable
        // (documented compatibility fallback, same as PublicProfileResource).
        $viewerNoCampus = $this->makeUser();
        $targetNoCampus = $this->makeUser([], ['profile_visibility' => 'campus']);
        $campusTarget = $this->makeUser(['campus_id' => $campusA->id], ['profile_visibility' => 'campus']);
        $this->assertDiscoverIds($viewerNoCampus, [$targetNoCampus->id], 'viewer without campus');

        // Viewer with campus: target without campus is hidden, same-campus visible.
        $viewerWithCampus = $this->makeUser(['campus_id' => $campusA->id]);
        $this->assertDiscoverIds($viewerWithCampus, [$campusTarget->id], 'viewer with campus vs target without');
    }

    public function test_matches_visibility_requires_an_active_match(): void
    {
        $viewer = $this->makeUser();
        $matchedTarget = $this->makeUser([], ['profile_visibility' => 'matches']);
        $this->makeUser([], ['profile_visibility' => 'matches']);
        $this->makeMatch($viewer, $matchedTarget, 'active');

        $this->assertDiscoverIds($viewer, [$matchedTarget->id]);
    }

    public function test_matches_visibility_hides_inactive_match(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUser([], ['profile_visibility' => 'matches']);
        $this->makeMatch($viewer, $target, 'unmatched');

        $this->assertDiscoverIds($viewer, []);
    }

    public function test_matched_public_profiles_remain_excluded_from_discover(): void
    {
        $viewer = $this->makeUser();
        $matched = $this->makeUser([], ['profile_visibility' => 'public']);
        $eligible = $this->makeUser([], ['profile_visibility' => 'public']);
        $this->makeMatch($viewer, $matched, 'active');

        $this->assertDiscoverIds($viewer, [$eligible->id]);
    }

    public function test_blocked_profiles_are_hidden_in_both_directions(): void
    {
        $viewer = $this->makeUser();
        $blockedByViewer = $this->makeUser([], ['profile_visibility' => 'public']);
        $blockingViewer = $this->makeUser([], ['profile_visibility' => 'public']);
        $eligible = $this->makeUser([], ['profile_visibility' => 'public']);

        BlockedUser::create(['blocker_id' => $viewer->id, 'blocked_id' => $blockedByViewer->id]);
        BlockedUser::create(['blocker_id' => $blockingViewer->id, 'blocked_id' => $viewer->id]);

        $this->assertDiscoverIds($viewer, [$eligible->id]);
    }

    public function test_show_age_and_show_campus_are_respected_in_discover_payload(): void
    {
        $campus = $this->makeCampus('A');
        $viewer = $this->makeUser(['campus_id' => $campus->id]);
        $target = $this->makeUser(
            ['campus_id' => $campus->id, 'age' => 33],
            ['profile_visibility' => 'public', 'show_age' => false, 'show_campus' => false],
        );

        $response = $this->actingAsToken($viewer)->getJson('/api/discover');
        $response->assertOk()->assertJsonCount(1, 'data');
        $item = $response->json('data.0');
        $this->assertSame($target->id, $item['user_id']);
        $this->assertNull($item['age']);
        $this->assertNull($item['campus_id']);
        $this->assertNull($item['campus']);
        $this->assertArrayNotHasKey('email', $item);
    }

    public function test_missing_settings_row_is_treated_as_campus_visibility(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUser(); // no settings row at all

        $this->assertDiscoverIds($viewer, [$target->id]);
    }

    public function test_inactive_and_deleted_users_never_appear(): void
    {
        $viewer = $this->makeUser();
        $this->makeUser([], ['profile_visibility' => 'public'], ['is_active' => false]);
        $deleted = $this->makeUser([], ['profile_visibility' => 'public']);
        $deleted->delete();
        $eligible = $this->makeUser([], ['profile_visibility' => 'public']);

        $this->assertDiscoverIds($viewer, [$eligible->id]);
    }

    public function test_pagination_total_excludes_hidden_profiles(): void
    {
        $viewer = $this->makeUser();
        $this->makeUser([], ['profile_visibility' => 'private']);
        $this->makeUser([], ['profile_visibility' => 'public']);
        $this->makeUser([], ['profile_visibility' => 'public']);

        $response = $this->actingAsToken($viewer)->getJson('/api/discover?per_page=1');
        $response->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('meta.total', 2);
    }

    /**
     * @param  array<int, int>  $expectedIds
     */
    private function assertDiscoverIds(User $viewer, array $expectedIds, string $label = ''): void
    {
        $response = $this->actingAsToken($viewer)->getJson('/api/discover?per_page=50');
        $response->assertOk();
        $ids = collect($response->json('data'))->pluck('user_id')->all();
        sort($ids);
        $expected = $expectedIds;
        sort($expected);
        $this->assertSame($expected, $ids, "Discover ids mismatch {$label}: ".$response->getContent());
        $this->assertSame(count($expected), (int) $response->json('meta.total'), "meta.total mismatch {$label}");
    }

    private function makeCampus(string $suffix): Campus
    {
        return Campus::create([
            'name' => 'Campus '.$suffix,
            'slug' => 'campus-'.strtolower($suffix),
            'is_active' => true,
        ]);
    }

    private function makeMatch(User $a, User $b, string $status): void
    {
        MatchModel::create([
            'user_low_id' => min($a->id, $b->id),
            'user_high_id' => max($a->id, $b->id),
            'status' => $status,
            'matched_at' => now(),
            'unmatched_at' => $status === 'unmatched' ? now() : null,
        ]);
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
            'age' => 20,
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
