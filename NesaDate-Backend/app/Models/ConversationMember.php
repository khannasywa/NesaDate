<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\Pivot;

/**
 * Pivot model for the composite-key `conversation_members` table.
 *
 * `Pivot` already disables auto-incrementing, so the composite key
 * (conversation_id, user_id) is never treated as an auto-increment id.
 * Prefer `updateExistingPivot()` / query-builder updates over `save()`
 * when modifying an existing membership row.
 */
class ConversationMember extends Pivot
{
    protected $table = 'conversation_members';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'joined_at' => 'datetime',
            'left_at' => 'datetime',
            'last_read_at' => 'datetime',
            'muted_until' => 'datetime',
            'is_favorite' => 'boolean',
            'is_muted' => 'boolean',
        ];
    }

    public function conversation(): BelongsTo
    {
        return $this->belongsTo(Conversation::class, 'conversation_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function lastReadMessage(): BelongsTo
    {
        return $this->belongsTo(Message::class, 'last_read_message_id');
    }
}
