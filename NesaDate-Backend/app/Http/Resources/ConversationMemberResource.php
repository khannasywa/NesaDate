<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ConversationMemberResource extends JsonResource
{
    /**
     * Transform the membership pivot into a displayable member.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'user_id' => $this->user_id,
            'role' => $this->role,
            'joined_at' => $this->joined_at?->toIso8601String(),
            'left_at' => $this->left_at?->toIso8601String(),
            'last_read_message_id' => $this->last_read_message_id,
            'last_read_at' => $this->last_read_at?->toIso8601String(),
            'is_favorite' => (bool) $this->is_favorite,
            'is_muted' => (bool) $this->is_muted,
            'muted_until' => $this->muted_until?->toIso8601String(),
            'user' => $this->whenLoaded(
                'user',
                fn () => $this->user?->profile
                    ? new PublicProfileResource($this->user->profile)
                    : null,
            ),
        ];
    }
}
