<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ProfileAvatarSecurityTest extends TestCase
{
    use RefreshDatabase;

    public function test_valid_own_avatar_path_is_accepted(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->patchJson('/api/profile', [
            'avatar_path' => 'avatars/'.$user->id.'/me.jpg',
        ])->assertOk()->assertJsonPath('data.avatar_path', 'avatars/'.$user->id.'/me.jpg');

        $this->assertSame('avatars/'.$user->id.'/me.jpg', $user->profile()->first()->avatar_path);
    }

    public function test_null_avatar_path_is_accepted_and_clears_avatar(): void
    {
        $user = $this->makeUser(['avatar_path' => 'avatars/1/old.png']);
        // Factory-created users above use sequential ids; set a valid one for this user.
        $user->profile()->update(['avatar_path' => 'avatars/'.$user->id.'/old.png']);

        $this->actingAsToken($user)->patchJson('/api/profile', [
            'avatar_path' => null,
        ])->assertOk()->assertJsonPath('data.avatar_path', null);

        $this->assertNull($user->profile()->first()->avatar_path);
    }

    public function test_traversal_avatar_paths_are_rejected(): void
    {
        $user = $this->makeUser();

        foreach ([
            '../secret.jpg',
            'avatars/'.$user->id.'/../secret.jpg',
            'avatars/'.$user->id.'/..hidden.jpg',
            '..\\avatars\\'.$user->id.'\\me.jpg',
        ] as $path) {
            $this->actingAsToken($user)->patchJson('/api/profile', [
                'avatar_path' => $path,
            ])->assertUnprocessable()->assertJsonValidationErrors(['avatar_path']);
        }
    }

    public function test_absolute_and_external_avatar_paths_are_rejected(): void
    {
        $user = $this->makeUser();

        foreach ([
            '/etc/passwd.jpg',
            'C:\\windows\\avatar.jpg',
            'https://evil.example/avatar.jpg',
            'http://evil.example/avatar.jpg',
            '//evil.example/avatar.jpg',
            'data:image/png;base64,iVBORw0KGgo=',
            'avatars/'.$user->id.'/me.jpg?x=1',
        ] as $path) {
            $this->actingAsToken($user)->patchJson('/api/profile', [
                'avatar_path' => $path,
            ])->assertUnprocessable()->assertJsonValidationErrors(['avatar_path']);
        }
    }

    public function test_avatar_path_pointing_to_another_user_is_rejected(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser();

        $this->actingAsToken($user)->patchJson('/api/profile', [
            'avatar_path' => 'avatars/'.$other->id.'/me.jpg',
        ])->assertUnprocessable()->assertJsonValidationErrors(['avatar_path']);

        $this->assertNull($user->profile()->first()->avatar_path);
    }

    public function test_avatar_path_pointing_to_story_or_chat_media_is_rejected(): void
    {
        $user = $this->makeUser();

        foreach ([
            'stories/'.$user->id.'/story.jpg',
            'chat/messages/chat.jpg',
            'avatars/'.$user->id.'/story.jpg.exe',
            'avatars/'.$user->id.'/notes.txt',
            'avatars/me.jpg',
            'avatar.jpg',
        ] as $path) {
            $this->actingAsToken($user)->patchJson('/api/profile', [
                'avatar_path' => $path,
            ])->assertUnprocessable()->assertJsonValidationErrors(['avatar_path']);
        }
    }

    public function test_legacy_unsafe_avatar_path_is_not_exposed_in_responses(): void
    {
        $owner = $this->makeUser();
        $owner->profile()->update(['avatar_path' => 'https://evil.example/x.jpg']);

        // Own-profile response sanitizes the legacy value.
        $own = $this->actingAsToken($owner)->getJson('/api/profile');
        $own->assertOk()->assertJsonPath('data.avatar_path', null);
        $this->assertStringNotContainsString('evil.example', (string) $own->getContent());

        // Another authenticated user's public-profile view also sanitizes it.
        $viewer = $this->makeUser();
        $owner->settings()->create(['profile_visibility' => 'public']);
        $public = $this->actingAsToken($viewer)->getJson('/api/discover');
        $public->assertOk();
        $this->assertStringNotContainsString('evil.example', (string) $public->getContent());
    }

    public function test_updating_other_profile_fields_still_works(): void
    {
        $user = $this->makeUser();

        $this->actingAsToken($user)->patchJson('/api/profile', [
            'nickname' => 'Nama Baru',
            'bio' => 'Halo dunia',
        ])->assertOk()
            ->assertJsonPath('data.nickname', 'Nama Baru')
            ->assertJsonPath('data.bio', 'Halo dunia');
    }

    private function makeUser(array $profileAttributes = []): User
    {
        $user = User::factory()->create();
        $user->profile()->create(array_merge([
            'nickname' => 'User '.$user->id,
        ], $profileAttributes));

        return $user;
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
