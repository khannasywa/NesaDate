<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class LikeResource extends JsonResource
{
    /**
     * Transform the like into a representation consumed by the likes lists.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $other = $this->relationLoaded('receiver')
            ? $this->receiver
            : ($this->relationLoaded('sender') ? $this->sender : null);

        return [
            'id' => $this->id,
            'user_id' => $other?->id,
            'created_at' => $this->created_at?->toIso8601String(),
            'liked_back' => $this->liked_back,
            'user' => $other?->profile
                ? new PublicProfileResource($other->profile)
                : null,
        ];
    }
}
