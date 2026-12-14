<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

#[Fillable(['name', 'slug', 'icon', 'category', 'sort_order', 'is_active'])]
class Interest extends Model
{
    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'sort_order' => 'integer',
            'is_active' => 'boolean',
        ];
    }

    public function users(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'user_interests', 'interest_id', 'user_id')
            ->withTimestamps('created_at', false);
    }

    public function profiles(): BelongsToMany
    {
        return $this->belongsToMany(Profile::class, 'user_interests', 'interest_id', 'user_id')
            ->withTimestamps('created_at', false);
    }
}
