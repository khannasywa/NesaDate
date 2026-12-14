<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserSettingResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'user_id' => $this->user_id,
            'profile_visibility' => $this->profile_visibility,
            'show_age' => $this->show_age,
            'show_campus' => $this->show_campus,
            'show_online_status' => $this->show_online_status,
            'allow_messages' => $this->allow_messages,
            'allow_story_replies' => $this->allow_story_replies,
            'notify_likes' => $this->notify_likes,
            'notify_matches' => $this->notify_matches,
            'notify_messages' => $this->notify_messages,
            'notify_community' => $this->notify_community,
            'daily_limit_minutes' => $this->daily_limit_minutes,
            'quiet_hours_start' => $this->quiet_hours_start,
            'quiet_hours_end' => $this->quiet_hours_end,
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
