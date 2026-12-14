<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MessageResource extends JsonResource
{
    /**
     * Transform the message into a representation consumed by the chat UI.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'conversation_id' => $this->conversation_id,
            'sender_id' => $this->sender_id,
            'is_mine' => $this->sender_id !== null && $this->sender_id === $request->user()?->id,
            'sender' => $this->whenLoaded(
                'sender',
                fn () => $this->sender?->profile
                    ? new PublicProfileResource($this->sender->profile)
                    : null,
            ),
            'type' => $this->type,
            'body' => $this->body,
            'media_path' => $this->media_path,
            'media_url' => $this->media_path && $this->id
                ? route('media.message', $this->id)
                : null,
            'story_id' => $this->story_id,
            'story' => $this->whenLoaded(
                'story',
                fn () => $this->story ? [
                    'id' => $this->story->id,
                    'user_id' => $this->story->user_id,
                    'media_path' => $this->story->media_path,
                    'media_type' => $this->story->media_type,
                    'media_url' => route('media.story', $this->story->id),
                ] : null,
            ),
            'reply_to_id' => $this->reply_to_id,
            'reply_to' => $this->whenLoaded(
                'replyTo',
                fn () => $this->replyTo ? [
                    'id' => $this->replyTo->id,
                    'sender_id' => $this->replyTo->sender_id,
                    'type' => $this->replyTo->type,
                    'body' => $this->replyTo->body,
                    'media_path' => $this->replyTo->media_path,
                ] : null,
            ),
            'edited_at' => $this->edited_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
