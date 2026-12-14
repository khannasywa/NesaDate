<?php

namespace App\Http\Resources;

use App\Models\ConversationMember;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ConversationResource extends JsonResource
{
    /**
     * Transform the conversation into a representation consumed by the chat UI.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $viewerId = $request->user()?->id;

        $members = $this->relationLoaded('members') ? $this->members : null;

        $members?->each(function ($member): void {
            if ($member->pivot !== null) {
                $member->pivot->setRelation('user', $member);
            }
        });

        /** @var ConversationMember|null $membership */
        $membership = $members?->firstWhere('id', $viewerId)?->pivot;

        $other = $this->type === 'direct' && $members !== null
            ? $members->firstWhere('id', '!=', $viewerId)
            : null;

        return [
            'id' => $this->id,
            'type' => $this->type,
            'name' => $this->name,
            'display_name' => $this->type === 'direct'
                ? $other?->profile?->nickname
                : $this->name,
            'avatar_path' => $this->avatar_path,
            'community_id' => $this->community_id,
            'other_user' => $other?->profile
                ? new PublicProfileResource($other->profile)
                : null,
            'members' => ConversationMemberResource::collection($this->whenLoaded('members')),
            'role' => $membership?->role,
            'is_favorite' => (bool) $membership?->is_favorite,
            'is_muted' => (bool) $membership?->is_muted,
            'last_read_message_id' => $membership?->last_read_message_id,
            'unread_count' => (int) ($this->unread_count ?? 0),
            'last_message' => $this->whenLoaded(
                'lastMessage',
                fn () => $this->lastMessage
                    ? new MessageResource($this->lastMessage)
                    : null,
            ),
            'last_message_at' => $this->last_message_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
