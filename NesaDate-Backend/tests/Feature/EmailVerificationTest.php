<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Auth\Notifications\VerifyEmail;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\URL;
use Tests\TestCase;

class EmailVerificationTest extends TestCase
{
    use RefreshDatabase;

    public function test_register_creates_unverified_user_and_sends_verification(): void
    {
        Notification::fake();

        $response = $this->postJson('/api/register', [
            'name' => 'Baru',
            'email' => 'baru@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
        ]);

        $response->assertCreated();
        $user = User::where('email', 'baru@example.com')->firstOrFail();
        $this->assertNull($user->email_verified_at);
        $this->assertFalse($user->hasVerifiedEmail());
        Notification::assertSentTo($user, VerifyEmail::class);
    }

    public function test_register_cannot_forge_email_verified_at(): void
    {
        Notification::fake();

        $this->postJson('/api/register', [
            'name' => 'Sneaky',
            'email' => 'sneaky@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
            'email_verified_at' => now()->toDateTimeString(),
        ])->assertCreated();

        $this->assertNull(User::where('email', 'sneaky@example.com')->firstOrFail()->email_verified_at);
    }

    public function test_valid_signed_verification_link_verifies_email(): void
    {
        $user = $this->makeUnverifiedUser();

        $this->get($this->signedVerificationUrl($user))->assertOk();

        $this->assertNotNull($user->fresh()->email_verified_at);
        $this->assertTrue($user->fresh()->hasVerifiedEmail());
    }

    public function test_invalid_hash_expired_and_tampered_links_are_rejected(): void
    {
        $user = $this->makeUnverifiedUser();

        // Signed correctly, but for the wrong email hash.
        $this->get($this->signedVerificationUrl($user, 'wrong-hash'))->assertForbidden();
        $this->assertNull($user->fresh()->email_verified_at);

        // Expired signature.
        $expired = URL::temporarySignedRoute('verification.verify', now()->subMinute(), [
            'id' => $user->id,
            'hash' => sha1($user->email),
        ]);
        $this->get($expired)->assertForbidden();
        $this->assertNull($user->fresh()->email_verified_at);

        // Tampered signature.
        $this->get($this->signedVerificationUrl($user).'tampered')->assertForbidden();
        $this->assertNull($user->fresh()->email_verified_at);

        // A valid link for this user cannot be replayed against another id.
        $other = $this->makeUnverifiedUser();
        $urlForUser = $this->signedVerificationUrl($user);
        $urlForOther = str_replace('/email/verify/'.$user->id.'/', '/email/verify/'.$other->id.'/', $urlForUser);
        $this->get($urlForOther)->assertForbidden();
        $this->assertNull($other->fresh()->email_verified_at);
    }

    public function test_verification_is_idempotent_for_already_verified_user(): void
    {
        $user = $this->makeUnverifiedUser();
        $url = $this->signedVerificationUrl($user);

        $this->get($url)->assertOk();
        $verifiedAt = $user->fresh()->email_verified_at;

        $this->get($url)->assertOk();
        $this->assertEquals($verifiedAt, $user->fresh()->email_verified_at);
    }

    public function test_resend_verification_is_uniform_and_requires_auth(): void
    {
        Notification::fake();
        $unverified = $this->makeUnverifiedUser();
        $verified = User::factory()->create(['email_verified_at' => now()]);

        $this->postJson('/api/email/verification-notification')->assertUnauthorized();

        $first = $this->actingAsToken($unverified)->postJson('/api/email/verification-notification');
        $first->assertAccepted();
        Notification::assertSentTo($unverified, VerifyEmail::class);

        // Already-verified accounts get the identical public response.
        $second = $this->actingAsToken($verified)->postJson('/api/email/verification-notification');
        $second->assertAccepted();
        $this->assertSame($first->getContent(), $second->getContent());
        Notification::assertNotSentTo($verified, VerifyEmail::class);
    }

    // ---------------------------------------------------------------
    // F-12 — enumeration-resistant public responses
    // ---------------------------------------------------------------

    public function test_login_failures_are_uniform_for_unknown_wrong_and_inactive(): void
    {
        $active = User::factory()->create(['email' => 'active@example.com', 'password' => 'correct-password']);
        User::factory()->create(['email' => 'inactive@example.com', 'password' => 'correct-password', 'is_active' => false]);

        $unknown = $this->postJson('/api/login', ['email' => 'ghost@example.com', 'password' => 'whatever123']);
        $wrongPassword = $this->postJson('/api/login', ['email' => 'active@example.com', 'password' => 'wrong-password']);
        $inactive = $this->postJson('/api/login', ['email' => 'inactive@example.com', 'password' => 'correct-password']);

        $unknown->assertUnprocessable();
        $wrongPassword->assertUnprocessable();
        $inactive->assertUnprocessable();

        $this->assertSame($unknown->getContent(), $wrongPassword->getContent());
        $this->assertSame($unknown->getContent(), $inactive->getContent());
    }

    public function test_valid_login_still_works(): void
    {
        User::factory()->create(['email' => 'ok@example.com', 'password' => 'correct-password']);

        $this->postJson('/api/login', ['email' => 'ok@example.com', 'password' => 'correct-password'])
            ->assertOk()
            ->assertJsonPath('data.email', 'ok@example.com')
            ->assertJsonStructure(['token', 'token_type']);
    }

    private function makeUnverifiedUser(): User
    {
        $user = User::factory()->create(['email_verified_at' => null]);
        $user->profile()->create(['nickname' => 'User '.$user->id]);
        $user->settings()->create([]);

        return $user->fresh();
    }

    private function signedVerificationUrl(User $user, ?string $hash = null): string
    {
        return URL::temporarySignedRoute('verification.verify', now()->addMinutes(60), [
            'id' => $user->id,
            'hash' => $hash ?? sha1($user->email),
        ]);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
