<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class NotificationResource extends JsonResource
{
    /**
     * Transform the notification into a representation that never serializes
     * the actor User model (which would expose email and account fields).
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'actor_id' => $this->actor_id,
            'type' => $this->type,
            'title' => $this->title,
            'body' => $this->body,
            'data' => $this->data,
            'read_at' => $this->read_at?->toIso8601String(),
            'actor' => $this->whenLoaded(
                'actor',
                fn () => $this->actor ? [
                    'id' => $this->actor->id,
                    'name' => $this->actor->name,
                    'profile' => $this->actor->profile
                        ? new PublicProfileResource($this->actor->profile)
                        : null,
                ] : null,
            ),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
