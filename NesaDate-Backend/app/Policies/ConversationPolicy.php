<?php

namespace App\Policies;

use App\Models\Conversation;
use App\Models\Message;
use App\Models\User;
use App\Services\ChatService;
use App\Services\MatchingService;

class ConversationPolicy
{
    public function __construct(
        private readonly ChatService $chat,
        private readonly MatchingService $matching,
    ) {}

    /**
     * A user may only access conversations they are an active member of.
     */
    public function view(User $user, Conversation $conversation): bool
    {
        $membership = $this->chat->membership($conversation, $user);

        if ($membership === null) {
            return false;
        }

        if ($conversation->type === 'direct') {
            $other = $this->chat->otherUser($conversation, $user);

            if ($other !== null && $this->matching->isBlockedBetween($user, $other)) {
                return false;
            }
        }

        return true;
    }

    public function send(User $user, Conversation $conversation): bool
    {
        return $this->view($user, $conversation);
    }

    public function manageMembers(User $user, Conversation $conversation): bool
    {
        if ($conversation->type !== 'group') {
            return false;
        }

        $membership = $this->chat->membership($conversation, $user);

        return $membership !== null && in_array($membership->role, ['admin', 'owner'], true);
    }

    public function updateRoles(User $user, Conversation $conversation): bool
    {
        if ($conversation->type !== 'group') {
            return false;
        }

        $membership = $this->chat->membership($conversation, $user);

        return $membership !== null && $membership->role === 'owner';
    }

    public function deleteMessage(User $user, Conversation $conversation, Message $message): bool
    {
        if (! $this->view($user, $conversation)) {
            return false;
        }

        if ($message->sender_id === $user->id) {
            return true;
        }

        if ($conversation->type !== 'group') {
            return false;
        }

        $membership = $this->chat->membership($conversation, $user);

        return $membership !== null && in_array($membership->role, ['admin', 'owner'], true);
    }
}
