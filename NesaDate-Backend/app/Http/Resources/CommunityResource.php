<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CommunityResource extends JsonResource
{
    /**
     * Transform the community without serializing the owner User model.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'username' => $this->username,
            'category' => $this->category,
            'description' => $this->description,
            'logo_path' => $this->logo_path,
            'cover_path' => $this->cover_path,
            'privacy' => $this->privacy,
            'owner_id' => $this->owner_id,
            'is_verified' => (bool) $this->is_verified,
            'owner' => $this->whenLoaded(
                'owner',
                fn () => $this->owner ? [
                    'id' => $this->owner->id,
                    'name' => $this->owner->name,
                    'profile' => $this->owner->profile
                        ? new PublicProfileResource($this->owner->profile)
                        : null,
                ] : null,
            ),
            'conversation' => $this->whenLoaded(
                'conversation',
                fn () => $this->conversation ? new ConversationResource($this->conversation) : null,
            ),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'deleted_at' => $this->deleted_at?->toIso8601String(),
        ];
    }
}
