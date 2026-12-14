<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\MatchingService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AllowMessagesTest extends TestCase
{
    use RefreshDatabase;

    public function test_everyone_allows_opening_direct_conversation_without_match(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUserWithSettings(['allow_messages' => 'everyone']);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertSuccessful();
    }

    public function test_matches_requires_an_active_match(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUserWithSettings(['allow_messages' => 'matches']);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertForbidden();

        app(MatchingService::class)->activateMatch($viewer, $target);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertSuccessful();
    }

    public function test_nobody_rejects_direct_conversation(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUserWithSettings(['allow_messages' => 'nobody']);

        app(MatchingService::class)->activateMatch($viewer, $target);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertForbidden();
    }

    public function test_missing_settings_row_falls_back_to_everyone(): void
    {
        // Documented compatibility: users without a user_settings row (no
        // DB default applied) are treated as 'everyone' at runtime in both
        // ChatService::openDirect and ensureCanParticipate. Registered
        // accounts always get a settings row (DB default 'matches'), so this
        // only affects legacy/factory rows without settings.
        $viewer = $this->makeUser();
        $target = $this->makeUser();
        $this->assertNull($target->settings);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertSuccessful();
    }

    public function test_settings_row_db_default_is_matches(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUser();
        $target->settings()->create([]); // DB default applies

        $this->assertSame('matches', $target->fresh()->settings->allow_messages);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertForbidden();
    }

    public function test_newly_registered_account_defaults_to_matches(): void
    {
        $viewer = $this->makeUser();

        $this->postJson('/api/register', [
            'name' => 'Terdaftar',
            'email' => 'registered@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
        ])->assertCreated();

        $target = User::where('email', 'registered@example.com')->firstOrFail();
        $this->assertSame('matches', $target->settings->allow_messages);

        $this->actingAsToken($viewer)->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertForbidden();
    }

    public function test_blocked_target_rejects_direct_conversation_in_both_directions(): void
    {
        $matching = app(MatchingService::class);

        $viewerA = $this->makeUser();
        $targetA = $this->makeUserWithSettings(['allow_messages' => 'everyone']);
        $matching->block($viewerA, $targetA, null);
        $this->actingAsToken($viewerA)->postJson('/api/conversations/direct', ['user_id' => $targetA->id])
            ->assertForbidden();

        $viewerB = $this->makeUser();
        $targetB = $this->makeUserWithSettings(['allow_messages' => 'everyone']);
        $matching->block($targetB, $viewerB, null);
        $this->actingAsToken($viewerB)->postJson('/api/conversations/direct', ['user_id' => $targetB->id])
            ->assertForbidden();
    }

    public function test_sending_is_rejected_after_target_switches_to_nobody(): void
    {
        $viewer = $this->makeUser();
        $target = $this->makeUserWithSettings(['allow_messages' => 'everyone']);

        $conversationId = $this->actingAsToken($viewer)
            ->postJson('/api/conversations/direct', ['user_id' => $target->id])
            ->assertSuccessful()
            ->json('data.id');

        $this->actingAsToken($viewer)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Pertama',
        ])->assertCreated();

        $target->settings()->update(['allow_messages' => 'nobody']);

        $this->actingAsToken($viewer)->postJson('/api/conversations/'.$conversationId.'/messages', [
            'type' => 'text',
            'body' => 'Kedua',
        ])->assertForbidden();
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create([
            'nickname' => 'User '.$user->id,
            'profile_completed_at' => now(),
        ]);

        return $user->fresh(['profile', 'settings']);
    }

    /**
     * @param  array<string, mixed>  $settings
     */
    private function makeUserWithSettings(array $settings): User
    {
        $user = $this->makeUser();
        $user->settings()->create($settings);

        return $user->fresh(['profile', 'settings']);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
