<?php

namespace App\Services;

use App\Models\Community;
use App\Models\CommunityMember;
use App\Models\Conversation;
use App\Models\ConversationMember;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class CommunityService
{
    public function __construct(
        private readonly ChatService $chat,
        private readonly MatchingService $matching,
    ) {}

    public function createCommunity(User $owner, array $data): Community
    {
        return DB::transaction(function () use ($owner, $data): Community {
            $name = $data['name'];
            $slugBase = Str::slug($data['slug'] ?? $name);
            $slug = $this->uniqueSlug($slugBase);
            $username = $this->uniqueUsername($data['username']);

            $community = new Community([
                'name' => $name,
                'slug' => $slug,
                'username' => ltrim($username, '@'),
                'category' => $data['category'],
                'description' => $data['description'] ?? null,
                'privacy' => $data['privacy'] ?? 'public',
            ]);
            $community->owner_id = $owner->id;
            $community->save();

            $conversation = Conversation::create([
                'type' => 'group',
                'name' => $name,
                'created_by_id' => $owner->id,
                'community_id' => $community->id,
            ]);

            CommunityMember::query()->updateOrInsert(
                ['community_id' => $community->id, 'user_id' => $owner->id],
                [
                    'role' => 'owner',
                    'status' => 'active',
                    'joined_at' => now(),
                    'created_at' => now(),
                    'updated_at' => now(),
                ],
            );

            $this->syncMemberToConversation($conversation, $owner->id, 'owner', true);

            return $community->fresh(['owner', 'conversation']);
        });
    }

    public function syncMemberToConversation(Conversation $conversation, int $userId, string $role, bool $active): void
    {
        if ($active) {
            // A user blocked with an existing conversation member is not
            // (re-)added to the community conversation. Existing active
            // memberships are left untouched (role sync only).
            $alreadyMember = ConversationMember::query()
                ->where('conversation_id', $conversation->id)
                ->where('user_id', $userId)
                ->whereNull('left_at')
                ->exists();

            if (! $alreadyMember && $this->isBlockedWithActiveMember($conversation, $userId)) {
                return;
            }
            ConversationMember::query()->updateOrInsert(
                ['conversation_id' => $conversation->id, 'user_id' => $userId],
                [
                    'role' => $role,
                    'joined_at' => now(),
                    'left_at' => null,
                    'updated_at' => now(),
                    'created_at' => now(),
                ],
            );
        } else {
            ConversationMember::query()
                ->where('conversation_id', $conversation->id)
                ->where('user_id', $userId)
                ->update(['left_at' => now(), 'updated_at' => now()]);
        }
    }

    public function banMember(Community $community, User $actor, int $userId): void
    {
        $this->ensureCanModerate($community, $actor, $userId, true);

        DB::transaction(function () use ($community, $userId): void {
            CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->update(['status' => 'banned', 'updated_at' => now()]);
            $community->load('conversation');
            if ($community->conversation) {
                $this->syncMemberToConversation($community->conversation, $userId, 'member', false);
            }
        });
    }

    /**
     * Approve a pending join request for a private community: the member
     * becomes active and is synced into the community conversation.
     */
    public function approveMember(Community $community, User $actor, int $userId): void
    {
        $this->ensureCanModerate($community, $actor, $userId, false);

        DB::transaction(function () use ($community, $userId): void {
            $member = CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->where('status', 'pending')
                ->first();

            abort_if($member === null, 404, 'Permintaan bergabung tidak ditemukan.');

            // Pivot models have no single primary key; update via query.
            CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->update(['status' => 'active', 'joined_at' => now(), 'updated_at' => now()]);

            $community->load('conversation');
            if ($community->conversation) {
                $this->syncMemberToConversation($community->conversation, $userId, $member->role, true);
            }
        });
    }

    /**
     * Reject a pending join request. The membership moves to `left`, so
     * the user may request to join again later.
     */
    public function rejectMember(Community $community, User $actor, int $userId): void
    {
        $this->ensureCanModerate($community, $actor, $userId, false);

        DB::transaction(function () use ($community, $userId): void {
            $updated = CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->where('status', 'pending')
                ->update(['status' => 'left', 'updated_at' => now()]);

            abort_if($updated === 0, 404, 'Permintaan bergabung tidak ditemukan.');
        });
    }

    public function unbanMember(Community $community, User $actor, int $userId): void
    {
        $this->ensureCanModerate($community, $actor, $userId, false);

        DB::transaction(function () use ($community, $userId): void {
            CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->update(['status' => 'left', 'updated_at' => now()]);
            // Do not auto-add to conversation; user must join again
        });
    }

    /**
     * Role hierarchy for moderation: owner > admin > moderator > member.
     * Nobody may ban themselves, the community owner may never be banned,
     * and an actor may only moderate members ranked strictly below them.
     */
    private function ensureCanModerate(Community $community, User $actor, int $userId, bool $isBan): void
    {
        if ($isBan && $actor->id === $userId) {
            abort(422, 'Anda tidak dapat membanned diri sendiri.');
        }

        abort_if($isBan && (int) $community->owner_id === $userId, 403, 'Owner komunitas tidak dapat dibanned.');

        $actorMembership = CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $actor->id)
            ->where('status', 'active')
            ->first();

        abort_if($actorMembership === null, 403, 'Anda bukan pengelola aktif komunitas ini.');

        $target = CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $userId)
            ->first();

        if ($target !== null) {
            abort_if(
                $this->roleRank($actorMembership->role) <= $this->roleRank($target->role),
                403,
                'Anda tidak dapat mengelola anggota dengan peran yang sama atau lebih tinggi.',
            );
        }
    }

    private function roleRank(string $role): int
    {
        return match ($role) {
            'owner' => 4,
            'admin' => 3,
            'moderator' => 2,
            default => 1,
        };
    }

    private function isBlockedWithActiveMember(Conversation $conversation, int $userId): bool
    {
        $memberIds = ConversationMember::query()
            ->where('conversation_id', $conversation->id)
            ->where('user_id', '!=', $userId)
            ->whereNull('left_at')
            ->pluck('user_id');

        if ($memberIds->isEmpty()) {
            return false;
        }

        $user = User::query()->find($userId);

        if ($user === null) {
            return false;
        }

        foreach ($memberIds as $memberId) {
            $member = User::query()->find($memberId);

            if ($member !== null && $this->matching->isBlockedBetween($user, $member)) {
                return true;
            }
        }

        return false;
    }

    public function transferOwnership(Community $community, User $currentOwner, int $newOwnerId): void
    {
        DB::transaction(function () use ($community, $currentOwner, $newOwnerId): void {
            $newOwnerMember = CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $newOwnerId)
                ->where('status', 'active')
                ->firstOrFail();

            $currentOwnerMember = CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $currentOwner->id)
                ->where('role', 'owner')
                ->where('status', 'active')
                ->firstOrFail();

            $currentOwnerMember->forceFill(['role' => 'admin'])->save();
            $newOwnerMember->forceFill(['role' => 'owner'])->save();
            $community->forceFill(['owner_id' => $newOwnerId])->save();

            $community->load('conversation');
            if ($community->conversation) {
                $this->syncMemberToConversation($community->conversation, $currentOwner->id, 'admin', true);
                $this->syncMemberToConversation($community->conversation, $newOwnerId, 'owner', true);
            }
        });
    }

    private function uniqueSlug(string $base): string
    {
        $slug = $base !== '' ? $base : 'community';
        $i = 1;
        while (Community::withTrashed()->where('slug', $slug)->exists()) {
            $slug = $base.'-'.$i;
            $i++;
        }

        return $slug;
    }

    private function uniqueUsername(string $username): string
    {
        $u = ltrim($username, '@');
        $base = $u !== '' ? $u : 'community';
        $candidate = $base;
        $i = 1;
        while (Community::withTrashed()->where('username', $candidate)->exists()) {
            $candidate = $base.$i;
            $i++;
        }

        return $candidate;
    }
}
