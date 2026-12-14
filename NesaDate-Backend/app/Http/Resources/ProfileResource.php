<?php

namespace App\Http\Resources;

use App\Models\Profile;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProfileResource extends JsonResource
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
            'user' => $this->whenLoaded(
                'user',
                fn () => [
                    'id' => $this->user->id,
                    'name' => $this->user->name,
                    'email' => $this->user->email,
                ],
            ),
            'nickname' => $this->nickname,
            'age' => $this->age,
            'gender' => $this->gender,
            'gender_label' => match ($this->gender) {
                'male' => 'Boy',
                'female' => 'Girl',
                default => $this->gender,
            },
            'connection_preference' => $this->connection_preference,
            'connection_preference_label' => match ($this->connection_preference) {
                'male' => 'Boy',
                'female' => 'Girl',
                'everyone' => 'Both',
                default => $this->connection_preference,
            },
            'campus_id' => $this->campus_id,
            'campus' => $this->whenLoaded(
                'campus',
                fn () => $this->campus ? new CampusResource($this->campus) : null,
            ),
            'interests' => InterestResource::collection($this->whenLoaded('interests')),
            'faculty' => $this->faculty,
            'study_program' => $this->study_program,
            'enrollment_year' => $this->enrollment_year,
            'avatar_path' => Profile::isSafeAvatarPathForUser($this->avatar_path, (int) $this->user_id)
                ? $this->avatar_path
                : null,
            'bio' => $this->bio,
            'city' => $this->city,
            'province' => $this->province,
            'is_discoverable' => $this->is_discoverable,
            'profile_completed_at' => $this->profile_completed_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
