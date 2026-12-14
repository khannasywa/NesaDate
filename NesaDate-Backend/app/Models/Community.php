<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

#[Fillable([
    'name',
    'slug',
    'username',
    'category',
    'description',
    'logo_path',
    'cover_path',
    'privacy',
])]
class Community extends Model
{
    use SoftDeletes;

    /**
     * `owner_id` and `is_verified` are intentionally not mass assignable;
     * ownership is transferred through an explicit transactional service and
     * verification is a staff action.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'is_verified' => 'boolean',
            'deleted_at' => 'datetime',
        ];
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function conversation(): HasOne
    {
        return $this->hasOne(Conversation::class, 'community_id');
    }

    public function members(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'community_members', 'community_id', 'user_id')
            ->using(CommunityMember::class)
            ->withPivot(['role', 'status', 'joined_at'])
            ->withTimestamps();
    }

    public function posts(): HasMany
    {
        return $this->hasMany(CommunityPost::class, 'community_id');
    }

    public function scopePublic(Builder $query): Builder
    {
        return $query->where('privacy', 'public');
    }
}
