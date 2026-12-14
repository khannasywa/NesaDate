<?php

namespace App\Services;

use App\Models\Notification;
use App\Models\User;

class NotificationService
{
    public function notify(User $user, string $type, string $title, ?string $body = null, ?array $data = null, ?int $actorId = null): void
    {
        if ($actorId !== null && $actorId === $user->id) {
            return;
        }
        $user->loadMissing('settings');
        $settings = $user->settings;
        if ($settings) {
            $allowed = match ($type) {
                'like' => (bool) $settings->notify_likes,
                'match' => (bool) $settings->notify_matches,
                'message' => (bool) $settings->notify_messages,
                'community' => (bool) $settings->notify_community,
                default => true,
            };
            if (! $allowed) {
                return;
            }
        }

        Notification::create([
            'user_id' => $user->id,
            'type' => $type,
            'title' => $title,
            'body' => $body,
            'data' => $data,
            'actor_id' => $actorId,
        ]);
    }
}
