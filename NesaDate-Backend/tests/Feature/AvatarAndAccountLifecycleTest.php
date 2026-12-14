<?php

namespace Tests\Feature;

use App\Models\Story;
use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AvatarAndAccountLifecycleTest extends TestCase
{
    use RefreshDatabase;

    public function test_user_can_upload_avatar_and_replace_the_old_one(): void
    {
        Storage::fake('private');
        $user = $this->makeUser();
        $oldPath = 'avatars/'.$user->id.'/old.jpg';
        Storage::disk('private')->put($oldPath, 'old-bytes');
        $user->profile()->update(['avatar_path' => $oldPath]);

        $response = $this->actingAsToken($user)->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('me.jpg', 200, 200),
        ]);

        $response->assertOk();
        $newPath = $response->json('data.avatar_path');
        $this->assertStringStartsWith('avatars/'.$user->id.'/', (string) $newPath);
        Storage::disk('private')->assertExists($newPath);
        Storage::disk('private')->assertMissing($oldPath);
        $this->assertSame($newPath, $user->profile()->first()->avatar_path);
    }

    public function test_avatar_upload_rejects_non_image_and_requires_auth(): void
    {
        Storage::fake('private');
        $user = $this->makeUser();

        $this->postJson('/api/profile/avatar')->assertUnauthorized();

        $this->actingAsToken($user)->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->create('doc.pdf', 100, 'application/pdf'),
        ])->assertUnprocessable()->assertJsonValidationErrors(['avatar']);
    }

    public function test_owner_can_download_own_avatar_media(): void
    {
        Storage::fake('private');
        $user = $this->makeUser();
        $path = 'avatars/'.$user->id.'/me.jpg';
        Storage::disk('private')->put($path, 'avatar-bytes');
        $user->profile()->update(['avatar_path' => $path]);

        $this->actingAsToken($user)->get('/api/profile/avatar/media')->assertOk();

        $other = $this->makeUser();
        $this->actingAsToken($other)->get('/api/profile/avatar/media')->assertNotFound();
    }

    public function test_forgot_password_is_uniform_for_known_and_unknown_emails(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'known@example.com']);

        $known = $this->postJson('/api/forgot-password', ['email' => 'known@example.com']);
        $known->assertAccepted();
        Notification::assertSentTo($user, ResetPassword::class);

        $unknown = $this->postJson('/api/forgot-password', ['email' => 'ghost@example.com']);
        $unknown->assertAccepted();
        $this->assertSame($known->getContent(), $unknown->getContent());
    }

    public function test_password_reset_revokes_tokens_and_allows_login_with_new_password(): void
    {
        $user = User::factory()->create(['email' => 'reset@example.com', 'password' => 'old-password-1']);
        $oldToken = $user->createToken('old-device')->plainTextToken;
        $token = Password::broker()->createToken($user);

        $this->postJson('/api/reset-password', [
            'token' => $token,
            'email' => 'reset@example.com',
            'password' => 'new-password-99',
            'password_confirmation' => 'new-password-99',
        ])->assertOk();

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer '.$oldToken)
            ->getJson('/api/user')
            ->assertUnauthorized();

        $this->postJson('/api/login', [
            'email' => 'reset@example.com',
            'password' => 'new-password-99',
        ])->assertOk();
    }

    public function test_reset_password_with_invalid_token_is_rejected(): void
    {
        User::factory()->create(['email' => 'reset2@example.com']);

        $this->postJson('/api/reset-password', [
            'token' => 'invalid-token',
            'email' => 'reset2@example.com',
            'password' => 'new-password-99',
            'password_confirmation' => 'new-password-99',
        ])->assertUnprocessable()->assertJsonValidationErrors(['token']);
    }

    public function test_account_deletion_requires_correct_password_and_revokes_tokens(): void
    {
        $user = User::factory()->create(['password' => 'correct-password']);
        $token = $user->createToken('device')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->deleteJson('/api/user', ['password' => 'wrong-password'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['password']);
        $this->assertNotSoftDeleted($user);

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->deleteJson('/api/user', ['password' => 'correct-password'])
            ->assertOk();

        $this->assertSoftDeleted($user);

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/user')
            ->assertUnauthorized();

        $this->postJson('/api/login', [
            'email' => $user->email,
            'password' => 'correct-password',
        ])->assertUnprocessable();
    }

    public function test_story_viewers_are_owner_only_and_privacy_safe(): void
    {
        $owner = $this->makeUser();
        $viewer = $this->makeUser();
        $viewer->profile()->update(['nickname' => 'Penonton']);
        $story = Story::create([
            'user_id' => $owner->id,
            'media_path' => 'stories/'.$owner->id.'/viewers.jpg',
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);

        $this->actingAsToken($viewer)->postJson('/api/stories/'.$story->id.'/views')->assertOk();

        $response = $this->actingAsToken($owner)->getJson('/api/stories/'.$story->id.'/views');
        $response->assertOk()->assertJsonPath('data.0.nickname', 'Penonton');
        $this->assertStringNotContainsString($viewer->email, (string) $response->getContent());
        $this->assertArrayNotHasKey('email', $response->json('data.0') ?? []);

        $this->actingAsToken($viewer)->getJson('/api/stories/'.$story->id.'/views')->assertForbidden();
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create(['nickname' => 'User '.$user->id]);
        $user->settings()->create([]);

        return $user->fresh(['profile', 'settings']);
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
