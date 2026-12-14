<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Validation\ValidationException;

#[Fillable([
    'conversation_id',
    'type',
    'body',
    'media_path',
    'story_id',
    'reply_to_id',
    'edited_at',
])]
class Message extends Model
{
    use SoftDeletes;

    /**
     * `sender_id` is intentionally not mass assignable; it must always be the
     * authenticated user and is set explicitly by the messaging service.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'edited_at' => 'datetime',
            'created_at' => 'datetime',
            'deleted_at' => 'datetime',
        ];
    }

    /**
     * Enforce the story-reply rules that cannot be expressed as a MySQL CHECK
     * constraint because `story_id` uses ON DELETE SET NULL (error 3823).
     */
    protected static function booted(): void
    {
        static::saving(function (Message $message): void {
            if ($message->type === 'story_reply' && $message->story_id === null) {
                throw ValidationException::withMessages([
                    'story_id' => 'The story_id field is required when type is story_reply.',
                ]);
            }

            if ($message->type !== 'story_reply' && $message->story_id !== null) {
                throw ValidationException::withMessages([
                    'story_id' => 'The story_id field must be null when type is not story_reply.',
                ]);
            }
        });
    }

    public function conversation(): BelongsTo
    {
        return $this->belongsTo(Conversation::class, 'conversation_id');
    }

    public function sender(): BelongsTo
    {
        return $this->belongsTo(User::class, 'sender_id');
    }

    public function story(): BelongsTo
    {
        return $this->belongsTo(Story::class, 'story_id');
    }

    public function replyTo(): BelongsTo
    {
        return $this->belongsTo(Message::class, 'reply_to_id');
    }

    public function replies(): HasMany
    {
        return $this->hasMany(Message::class, 'reply_to_id');
    }

    /**
     * Messages that have not been soft deleted.
     */
    public function scopeVisible(Builder $query): Builder
    {
        return $query->whereNull('deleted_at');
    }
}
