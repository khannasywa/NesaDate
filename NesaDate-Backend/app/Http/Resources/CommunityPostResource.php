<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CommunityPostResource extends JsonResource
{
    /**
     * Transform the post without serializing the author User model.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'community_id' => $this->community_id,
            'author_id' => $this->author_id,
            'category' => $this->category,
            'title' => $this->title,
            'body' => $this->body,
            'media_path' => $this->media_path,
            'is_pinned' => (bool) $this->is_pinned,
            'published_at' => $this->published_at?->toIso8601String(),
            'author' => $this->whenLoaded(
                'author',
                fn () => $this->author ? [
                    'id' => $this->author->id,
                    'name' => $this->author->name,
                    'profile' => $this->author->profile
                        ? new PublicProfileResource($this->author->profile)
                        : null,
                ] : null,
            ),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'deleted_at' => $this->deleted_at?->toIso8601String(),
        ];
    }
}
