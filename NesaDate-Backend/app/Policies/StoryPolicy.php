<?php

namespace App\Policies;

use App\Models\Story;
use App\Models\User;
use App\Services\StoryService;

class StoryPolicy
{
    public function __construct(private readonly StoryService $stories) {}

    public function view(User $user, Story $story): bool
    {
        return $this->stories->isVisibleTo($story, $user);
    }

    public function interact(User $user, Story $story): bool
    {
        // Engagement interactions (like) are for other people's stories;
        // the owner may view their own story but may not like it.
        return $story->user_id !== $user->id
            && $this->stories->isVisibleTo($story, $user);
    }

    public function delete(User $user, Story $story): bool
    {
        return $story->user_id === $user->id;
    }
}
