<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'user_id',
    'profile_visibility',
    'show_age',
    'show_campus',
    'show_online_status',
    'allow_messages',
    'allow_story_replies',
    'notify_likes',
    'notify_matches',
    'notify_messages',
    'notify_community',
    'daily_limit_minutes',
    'quiet_hours_start',
    'quiet_hours_end',
])]
class UserSetting extends Model
{
    protected $primaryKey = 'user_id';

    public $incrementing = false;

    protected $keyType = 'int';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'show_age' => 'boolean',
            'show_campus' => 'boolean',
            'show_online_status' => 'boolean',
            'allow_story_replies' => 'boolean',
            'notify_likes' => 'boolean',
            'notify_matches' => 'boolean',
            'notify_messages' => 'boolean',
            'notify_community' => 'boolean',
            'daily_limit_minutes' => 'integer',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }
}
