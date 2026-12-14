<?php

namespace Tests\Feature;

use App\Models\Notification;
use App\Models\User;
use App\Services\NotificationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class NotificationApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_notifications_index_requires_auth(): void
    {
        $this->getJson('/api/notifications')->assertUnauthorized();
    }

    public function test_user_can_list_own_notifications(): void
    {
        $user = $this->makeUser();
        Notification::create([
            'user_id' => $user->id,
            'type' => 'like',
            'title' => 'Test',
            'body' => 'Body',
        ]);
        $res = $this->actingAsToken($user)->getJson('/api/notifications');
        $res->assertOk();
    }

    public function test_user_cannot_read_others_notification(): void
    {
        $user = $this->makeUser();
        $other = $this->makeUser();
        $n = Notification::create([
            'user_id' => $other->id,
            'type' => 'like',
            'title' => 'Test',
        ]);
        $this->actingAsToken($user)->postJson('/api/notifications/'.$n->id.'/read')->assertForbidden();
    }

    public function test_user_can_read_own_notification(): void
    {
        $user = $this->makeUser();
        $n = Notification::create([
            'user_id' => $user->id,
            'type' => 'like',
            'title' => 'Test',
        ]);
        $this->actingAsToken($user)->postJson('/api/notifications/'.$n->id.'/read')->assertOk();
        $this->assertNotNull($n->fresh()->read_at);
    }

    public function test_read_all_notifications(): void
    {
        $user = $this->makeUser();
        Notification::create(['user_id' => $user->id, 'type' => 'like', 'title' => 'A']);
        Notification::create(['user_id' => $user->id, 'type' => 'match', 'title' => 'B']);
        $this->actingAsToken($user)->postJson('/api/notifications/read-all')->assertOk();
        $this->assertSame(0, Notification::where('user_id', $user->id)->whereNull('read_at')->count());
    }

    public function test_delete_own_notification(): void
    {
        $user = $this->makeUser();
        $n = Notification::create(['user_id' => $user->id, 'type' => 'like', 'title' => 'Test']);
        $this->actingAsToken($user)->deleteJson('/api/notifications/'.$n->id)->assertOk();
        $this->assertDatabaseMissing('notifications', ['id' => $n->id]);
    }

    public function test_notification_service_respects_notify_likes_false(): void
    {
        $user = $this->makeUser();
        $user->settings()->updateOrCreate(['user_id' => $user->id], ['notify_likes' => false]);
        $actor = $this->makeUser(['name' => 'Actor']);
        app(NotificationService::class)->notify($user, 'like', 'Like', 'Body', null, $actor->id);
        $this->assertSame(0, Notification::where('user_id', $user->id)->count());
    }

    public function test_notification_service_respects_notify_matches_false(): void
    {
        $user = $this->makeUser();
        $user->settings()->updateOrCreate(['user_id' => $user->id], ['notify_matches' => false]);
        $actor = $this->makeUser(['name' => 'Actor']);
        app(NotificationService::class)->notify($user, 'match', 'Match', 'Body', null, $actor->id);
        $this->assertSame(0, Notification::where('user_id', $user->id)->count());
    }

    public function test_notification_service_respects_notify_messages_false(): void
    {
        $user = $this->makeUser();
        $user->settings()->updateOrCreate(['user_id' => $user->id], ['notify_messages' => false]);
        $actor = $this->makeUser(['name' => 'Actor']);
        app(NotificationService::class)->notify($user, 'message', 'Msg', 'Body', null, $actor->id);
        $this->assertSame(0, Notification::where('user_id', $user->id)->count());
    }

    public function test_notification_service_respects_notify_community_false(): void
    {
        $user = $this->makeUser();
        $user->settings()->updateOrCreate(['user_id' => $user->id], ['notify_community' => false]);
        $actor = $this->makeUser(['name' => 'Actor']);
        app(NotificationService::class)->notify($user, 'community', 'Comm', 'Body', null, $actor->id);
        $this->assertSame(0, Notification::where('user_id', $user->id)->count());
    }

    public function test_notification_service_does_not_notify_self(): void
    {
        $user = $this->makeUser();
        app(NotificationService::class)->notify($user, 'like', 'Like', 'Body', null, $user->id);
        $this->assertSame(0, Notification::where('user_id', $user->id)->count());
    }

    private function makeUser(array $attributes = []): User
    {
        $user = User::factory()->create($attributes);
        $user->profile()->create([
            'nickname' => $attributes['name'] ?? 'User '.$user->id,
        ]);

        return $user;
    }

    private function actingAsToken(User $user): self
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('auth-token')->plainTextToken);
    }
}
