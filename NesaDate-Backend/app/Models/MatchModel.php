<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Named MatchModel because `match` is a reserved keyword in PHP 8+.
 */
#[Fillable(['user_low_id', 'user_high_id', 'status', 'matched_at', 'unmatched_at', 'unmatched_by'])]
class MatchModel extends Model
{
    protected $table = 'matches';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'matched_at' => 'datetime',
            'unmatched_at' => 'datetime',
        ];
    }

    public function userLow(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_low_id');
    }

    public function userHigh(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_high_id');
    }

    public function unmatchedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'unmatched_by');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('status', 'active');
    }
}
