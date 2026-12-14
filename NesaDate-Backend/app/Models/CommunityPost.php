<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\SoftDeletes;

#[Fillable([
    'community_id',
    'category',
    'title',
    'body',
    'media_path',
])]
class CommunityPost extends Model
{
    use SoftDeletes;

    /**
     * `author_id` and `is_pinned` are intentionally not mass assignable;
     * authorship is set from the authenticated user and pinning is a
     * moderator action.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'is_pinned' => 'boolean',
            'published_at' => 'datetime',
            'deleted_at' => 'datetime',
        ];
    }

    public function community(): BelongsTo
    {
        return $this->belongsTo(Community::class, 'community_id');
    }

    public function author(): BelongsTo
    {
        return $this->belongsTo(User::class, 'author_id');
    }

    public function reactions(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'community_post_reactions', 'post_id', 'user_id')
            ->withPivot('reaction')
            ->withTimestamps('created_at', false);
    }
}
