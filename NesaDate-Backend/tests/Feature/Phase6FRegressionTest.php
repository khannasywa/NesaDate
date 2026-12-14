<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class Phase6FRegressionTest extends TestCase
{
    use RefreshDatabase;

    /**
     * Regression (live smoke 6F): an unauthenticated request without
     * `Accept: application/json` to a protected API route must answer
     * 401 JSON, not 500 from the missing web `login` route.
     */
    public function test_unauthenticated_plain_request_to_api_returns_401_json(): void
    {
        $this->get('/api/user')
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Unauthenticated.');

        $this->get('/api/profile/avatar/media')
            ->assertUnauthorized()
            ->assertJsonPath('message', 'Unauthenticated.');
    }

    public function test_password_reset_landing_route_resolves_and_shows_token(): void
    {
        $url = route('password.reset', [
            'token' => 'test-token-abc123',
            'email' => 'someone@example.com',
        ]);

        $this->get($url)
            ->assertOk()
            ->assertSee('test-token-abc123')
            ->assertSee('someone@example.com');
    }

    public function test_forgot_password_notification_url_resolves_to_landing_page(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'resettable@example.com']);

        $this->postJson('/api/forgot-password', ['email' => 'resettable@example.com'])
            ->assertAccepted();

        Notification::assertSentTo($user, ResetPassword::class,
            function (ResetPassword $notification, array $channels) use ($user): bool {
                $mail = $notification->toMail($user);

                $this->assertStringContainsString('/password-reset/'.$notification->token, (string) $mail->actionUrl);

                return true;
            });
    }
}
