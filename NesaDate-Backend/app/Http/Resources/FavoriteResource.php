<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class FavoriteResource extends JsonResource
{
    /**
     * Transform the favorite into a representation consumed by the favorites list.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $favoriteUser = $this->relationLoaded('favoriteUser')
            ? $this->favoriteUser
            : null;

        return [
            'id' => $this->id,
            'user_id' => $this->favorite_user_id,
            'created_at' => $this->created_at?->toIso8601String(),
            'user' => $favoriteUser?->profile
                ? new PublicProfileResource($favoriteUser->profile)
                : null,
        ];
    }
}
