<?php

namespace App\Policies;

use App\Models\Community;
use App\Models\CommunityMember;
use App\Models\CommunityPost;
use App\Models\User;

class CommunityPolicy
{
    public function view(User $user, Community $community): bool
    {
        if ($community->privacy === 'public') {
            return true;
        }

        return $this->activeMembership($user->id, $community->id) !== null;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['admin', 'owner', 'moderator'], true);
    }

    public function delete(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['owner', 'admin'], true);
    }

    public function manageMembers(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['owner', 'admin', 'moderator'], true);
    }

    public function updateMemberRole(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['owner', 'admin'], true);
    }

    public function createPost(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['member', 'moderator', 'admin', 'owner'], true);
    }

    public function updatePost(User $user, CommunityPost $post): bool
    {
        $membership = $this->activeMembership($user->id, $post->community_id);

        if ($membership === null) {
            return false;
        }

        if ((int) $post->author_id === (int) $user->id) {
            return true;
        }

        return in_array($membership->role, ['moderator', 'admin', 'owner'], true);
    }

    public function deletePost(User $user, CommunityPost $post): bool
    {
        $membership = $this->activeMembership($user->id, $post->community_id);

        if ($membership === null) {
            return false;
        }

        if ((int) $post->author_id === (int) $user->id) {
            return true;
        }

        return in_array($membership->role, ['moderator', 'admin', 'owner'], true);
    }

    public function react(User $user, Community $community): bool
    {
        $membership = $this->activeMembership($user->id, $community->id);

        return $membership !== null && in_array($membership->role, ['member', 'moderator', 'admin', 'owner'], true);
    }

    private function activeMembership(int $userId, int $communityId): ?CommunityMember
    {
        return CommunityMember::query()
            ->where('community_id', $communityId)
            ->where('user_id', $userId)
            ->where('status', 'active')
            ->first();
    }
}
