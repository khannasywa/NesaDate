<?php

namespace App\Http\Resources;

use App\Models\Profile;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class BlockedUserResource extends JsonResource
{
    /**
     * Transform the block into a minimal representation for the block list.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $blocked = $this->relationLoaded('blocked') ? $this->blocked : null;

        return [
            'id' => $this->id,
            'user_id' => $this->blocked_id,
            'reason' => $this->reason,
            'created_at' => $this->created_at?->toIso8601String(),
            'user' => $blocked ? [
                'id' => $blocked->id,
                'nickname' => $blocked->profile?->nickname,
                'avatar_path' => $blocked->profile && Profile::isSafeAvatarPathForUser($blocked->profile->avatar_path, (int) $blocked->id)
                    ? $blocked->profile->avatar_path
                    : null,
            ] : null,
        ];
    }
}
