<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MatchResource extends JsonResource
{
    /**
     * Transform the match into a representation consumed by the matches list.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $other = $this->resolveOtherUser($request);

        return [
            'id' => $this->id,
            'status' => $this->status,
            'matched_at' => $this->matched_at?->toIso8601String(),
            'unmatched_at' => $this->unmatched_at?->toIso8601String(),
            'unmatched_by' => $this->unmatched_by,
            'created_at' => $this->created_at?->toIso8601String(),
            'other_user' => $other?->profile
                ? new PublicProfileResource($other->profile)
                : null,
        ];
    }

    private function resolveOtherUser(Request $request): ?User
    {
        $currentUserId = $request->user()?->id;

        if ($this->user_low_id === $currentUserId) {
            return $this->userHigh;
        }

        if ($this->user_high_id === $currentUserId) {
            return $this->userLow;
        }

        return null;
    }
}
