<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class StoryResource extends JsonResource
{
    /**
     * Transform the story into a representation consumed by the story UI.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'user' => $this->whenLoaded(
                'user',
                fn () => $this->user?->profile
                    ? new PublicProfileResource($this->user->profile)
                    : null,
            ),
            'media_path' => $this->media_path,
            'media_url' => $this->id ? route('media.story', $this->id) : null,
            'media_type' => $this->media_type,
            'caption' => $this->caption,
            'duration_seconds' => $this->duration_seconds,
            'visibility' => $this->visibility,
            'views_count' => (int) ($this->views_count ?? 0),
            'likes_count' => (int) ($this->likes_count ?? 0),
            'is_viewed' => (bool) ($this->is_viewed ?? false),
            'is_liked' => (bool) ($this->is_liked ?? false),
            'expires_at' => $this->expires_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
