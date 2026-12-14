<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SecurityHardeningTest extends TestCase
{
    use RefreshDatabase;

    public function test_login_attempts_are_rate_limited(): void
    {
        $payload = [
            'email' => 'bruteforce@example.com',
            'password' => 'wrong-password',
        ];

        for ($attempt = 0; $attempt < 5; $attempt++) {
            $this->postJson('/api/login', $payload)->assertUnprocessable();
        }

        $this->postJson('/api/login', $payload)
            ->assertStatus(429)
            ->assertHeader('Retry-After');
    }

    public function test_registration_is_rate_limited(): void
    {
        for ($attempt = 0; $attempt < 5; $attempt++) {
            $this->postJson('/api/register', [])->assertUnprocessable();
        }

        $this->postJson('/api/register', [])
            ->assertStatus(429)
            ->assertHeader('Retry-After');
    }

    public function test_authenticated_writes_have_a_stricter_limit_than_reads(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('auth-token')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/user')
            ->assertOk()
            ->assertHeader('X-RateLimit-Limit', '120');

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->postJson('/api/likes', [])
            ->assertUnprocessable()
            ->assertHeader('X-RateLimit-Limit', '60');
    }

    public function test_api_responses_include_security_headers(): void
    {
        $this->getJson('/api/user')
            ->assertUnauthorized()
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('Referrer-Policy', 'strict-origin-when-cross-origin')
            ->assertHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()')
            ->assertHeader('X-Permitted-Cross-Domain-Policies', 'none');
    }

    public function test_cors_rejects_unknown_origins_and_allows_configured_ones(): void
    {
        $this->assertNotContains('*', config('cors.allowed_origins'));
        $this->assertFalse(config('cors.supports_credentials'));

        $this->call('OPTIONS', '/api/login', [], [], [], [
            'HTTP_ORIGIN' => 'https://evil.example',
            'HTTP_ACCESS_CONTROL_REQUEST_METHOD' => 'POST',
        ])->assertHeaderMissing('Access-Control-Allow-Origin');

        config(['cors.allowed_origins' => ['https://app.example']]);

        $this->call('OPTIONS', '/api/login', [], [], [], [
            'HTTP_ORIGIN' => 'https://app.example',
            'HTTP_ACCESS_CONTROL_REQUEST_METHOD' => 'POST',
        ])->assertHeader('Access-Control-Allow-Origin', 'https://app.example');
    }

    public function test_sanctum_tokens_expire_after_the_configured_lifetime(): void
    {
        $this->assertSame(43200, (int) config('sanctum.expiration'));

        $user = User::factory()->create();
        $token = $user->createToken('auth-token');
        $token->accessToken->forceFill([
            'created_at' => now()->subMinutes(43201),
        ])->save();

        $this->app['auth']->forgetGuards();

        $this->withHeader('Authorization', 'Bearer '.$token->plainTextToken)
            ->getJson('/api/user')
            ->assertUnauthorized();
    }

    public function test_expired_sanctum_tokens_are_scheduled_for_pruning(): void
    {
        $this->artisan('schedule:list')->assertSuccessful();

        $event = collect($this->app->make(Schedule::class)->events())
            ->first(fn (Event $event): bool => str_contains((string) $event->command, 'sanctum:prune-expired'));

        $this->assertNotNull($event, 'The sanctum:prune-expired command is not scheduled.');
        $this->assertSame('0 1 * * *', $event->expression);
        $this->assertTrue($event->withoutOverlapping);
    }
}
