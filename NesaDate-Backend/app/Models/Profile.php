<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

#[Fillable([
    'user_id',
    'nickname',
    'age',
    'gender',
    'connection_preference',
    'campus_id',
    'faculty',
    'study_program',
    'enrollment_year',
    'avatar_path',
    'bio',
    'city',
    'province',
    'is_discoverable',
    'profile_completed_at',
])]
class Profile extends Model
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
            'age' => 'integer',
            'enrollment_year' => 'integer',
            'is_discoverable' => 'boolean',
            'profile_completed_at' => 'datetime',
        ];
    }

    /**
     * Avatar paths are internal storage paths owned by the profile user in
     * the form `avatars/{user_id}/{image-file}`. There is no avatar upload
     * endpoint yet, so clients may only reference a path in their own
     * avatars directory: no traversal, absolute paths, backslashes, NUL
     * bytes, whitespace, URL schemes/query/fragment, other users' folders,
     * or story/chat media directories.
     */
    public static function isSafeAvatarPathForUser(?string $path, int $userId): bool
    {
        if ($path === null || $path === '') {
            return $path === null;
        }

        if ($path !== trim($path)
            || str_contains($path, '\\')
            || str_contains($path, "\0")
            || str_contains($path, '..')
            || str_contains($path, '://')
            || str_contains($path, '?')
            || str_contains($path, '#')
            || str_starts_with($path, '/')) {
            return false;
        }

        return preg_match('#^avatars/(\d+)/([A-Za-z0-9][A-Za-z0-9._-]*\.(?:jpg|jpeg|png|webp|gif))$#', $path, $matches) === 1
            && (int) $matches[1] === $userId;
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function campus(): BelongsTo
    {
        return $this->belongsTo(Campus::class, 'campus_id');
    }

    public function interests(): BelongsToMany
    {
        return $this->belongsToMany(Interest::class, 'user_interests', 'user_id', 'interest_id')
            ->withTimestamps('created_at', false);
    }
}
