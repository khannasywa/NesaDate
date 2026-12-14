<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Illuminate\Contracts\Auth\MustVerifyEmail;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

#[Fillable(['name', 'email', 'password', 'is_active', 'last_active_at'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable implements MustVerifyEmail
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable, SoftDeletes;

    /**
     * `role` is intentionally not mass assignable to prevent privilege escalation
     * through mass assignment. Set it explicitly in admin flows.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_active' => 'boolean',
            'last_active_at' => 'datetime',
            'deleted_at' => 'datetime',
        ];
    }

    // ---------------------------------------------------------------------
    // Profile & onboarding
    // ---------------------------------------------------------------------

    /**
     * Users may exist without a profile row until onboarding is first saved.
     */
    public function profile(): HasOne
    {
        return $this->hasOne(Profile::class, 'user_id');
    }

    public function settings(): HasOne
    {
        return $this->hasOne(UserSetting::class, 'user_id');
    }

    public function photos(): HasMany
    {
        return $this->hasMany(UserPhoto::class, 'user_id');
    }

    public function interests(): BelongsToMany
    {
        return $this->belongsToMany(Interest::class, 'user_interests', 'user_id', 'interest_id')
            ->withTimestamps('created_at', false);
    }

    // ---------------------------------------------------------------------
    // Discovery: likes, passes, matches, favorites, blocks
    // ---------------------------------------------------------------------

    public function sentLikes(): HasMany
    {
        return $this->hasMany(Like::class, 'sender_id');
    }

    public function receivedLikes(): HasMany
    {
        return $this->hasMany(Like::class, 'receiver_id');
    }

    public function passes(): HasMany
    {
        return $this->hasMany(Pass::class, 'user_id');
    }

    public function passedBy(): HasMany
    {
        return $this->hasMany(Pass::class, 'passed_user_id');
    }

    public function matchesAsLow(): HasMany
    {
        return $this->hasMany(MatchModel::class, 'user_low_id');
    }

    public function matchesAsHigh(): HasMany
    {
        return $this->hasMany(MatchModel::class, 'user_high_id');
    }

    public function favorites(): HasMany
    {
        return $this->hasMany(Favorite::class, 'user_id');
    }

    public function favoritedBy(): HasMany
    {
        return $this->hasMany(Favorite::class, 'favorite_user_id');
    }

    public function blocks(): HasMany
    {
        return $this->hasMany(BlockedUser::class, 'blocker_id');
    }

    public function blockedBy(): HasMany
    {
        return $this->hasMany(BlockedUser::class, 'blocked_id');
    }

    // ---------------------------------------------------------------------
    // Chat
    // ---------------------------------------------------------------------

    public function createdConversations(): HasMany
    {
        return $this->hasMany(Conversation::class, 'created_by_id');
    }

    public function conversations(): BelongsToMany
    {
        return $this->belongsToMany(Conversation::class, 'conversation_members', 'user_id', 'conversation_id')
            ->using(ConversationMember::class)
            ->withPivot([
                'role',
                'joined_at',
                'left_at',
                'last_read_message_id',
                'last_read_at',
                'is_favorite',
                'is_muted',
                'muted_until',
            ])
            ->withTimestamps();
    }

    public function messages(): HasMany
    {
        return $this->hasMany(Message::class, 'sender_id');
    }

    // ---------------------------------------------------------------------
    // Stories
    // ---------------------------------------------------------------------

    public function stories(): HasMany
    {
        return $this->hasMany(Story::class, 'user_id');
    }

    // ---------------------------------------------------------------------
    // Communities
    // ---------------------------------------------------------------------

    public function ownedCommunities(): HasMany
    {
        return $this->hasMany(Community::class, 'owner_id');
    }

    public function communities(): BelongsToMany
    {
        return $this->belongsToMany(Community::class, 'community_members', 'user_id', 'community_id')
            ->using(CommunityMember::class)
            ->withPivot(['role', 'status', 'joined_at'])
            ->withTimestamps();
    }

    public function communityPosts(): HasMany
    {
        return $this->hasMany(CommunityPost::class, 'author_id');
    }

    // ---------------------------------------------------------------------
    // Notifications
    // ---------------------------------------------------------------------

    /**
     * The application uses its own notifications table (type/title/body/data/actor_id)
     * instead of Laravel's polymorphic database-notifications schema. This overrides
     * the relationship provided by the Notifiable trait on purpose; do not use the
     * `database` notification channel on this model.
     */
    public function notifications(): HasMany
    {
        return $this->hasMany(Notification::class, 'user_id');
    }

    // ---------------------------------------------------------------------
    // Scopes
    // ---------------------------------------------------------------------

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isModerator(): bool
    {
        return in_array($this->role, ['moderator', 'admin'], true);
    }
}
