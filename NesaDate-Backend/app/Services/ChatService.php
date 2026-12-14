<?php

namespace App\Services;

use App\Models\Conversation;
use App\Models\ConversationMember;
use App\Models\MatchModel;
use App\Models\Message;
use App\Models\Story;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Throwable;

class ChatService
{
    public function __construct(private readonly MatchingService $matching) {}

    /**
     * The canonical key shared by both participants of a direct chat.
     */
    public function directKeyFor(int $firstUserId, int $secondUserId): string
    {
        return min($firstUserId, $secondUserId).':'.max($firstUserId, $secondUserId);
    }

    /**
     * Resolve the active membership of a user in a conversation.
     */
    public function membership(Conversation $conversation, User $user, bool $activeOnly = true): ?ConversationMember
    {
        $query = ConversationMember::query()
            ->where('conversation_id', $conversation->id)
            ->where('user_id', $user->id);

        if ($activeOnly) {
            $query->whereNull('left_at');
        }

        return $query->first();
    }

    /**
     * The other participant of a direct conversation.
     */
    public function otherUser(Conversation $conversation, User $user): ?User
    {
        if ($conversation->type !== 'direct' || $conversation->direct_key === null) {
            return null;
        }

        [$low, $high] = array_map('intval', explode(':', $conversation->direct_key));

        $otherId = $low === $user->id ? $high : $low;

        return User::query()->find($otherId);
    }

    /**
     * Open (or reuse) the single direct conversation between two users.
     */
    public function openDirect(User $initiator, User $target): Conversation
    {
        $this->ensureNotBlocked($initiator, $target);

        $target->loadMissing('settings');
        $allow = $target->settings?->allow_messages ?? 'everyone';
        if ($allow === 'nobody') {
            abort(403, 'Pengguna ini tidak menerima pesan.');
        }
        if ($allow === 'matches') {
            $hasMatch = MatchModel::query()
                ->where(function ($q) use ($initiator, $target) {
                    $q->where('user_low_id', min($initiator->id, $target->id))
                        ->where('user_high_id', max($initiator->id, $target->id));
                })
                ->where('status', 'active')
                ->exists();
            if (! $hasMatch) {
                abort(403, 'Anda hanya dapat mengirim pesan ke pengguna yang sudah match.');
            }
        }

        $key = $this->directKeyFor($initiator->id, $target->id);

        return DB::transaction(function () use ($initiator, $target, $key): Conversation {
            $conversation = Conversation::query()
                ->where('direct_key', $key)
                ->lockForUpdate()
                ->first();

            if ($conversation === null) {
                try {
                    $conversation = Conversation::create([
                        'type' => 'direct',
                        'created_by_id' => $initiator->id,
                        'direct_key' => $key,
                    ]);
                } catch (UniqueConstraintViolationException) {
                    $conversation = Conversation::query()
                        ->where('direct_key', $key)
                        ->lockForUpdate()
                        ->firstOrFail();
                }
            }

            $this->restoreMembership($conversation, $initiator, 'member');
            $this->restoreMembership($conversation, $target, 'member');

            return $conversation;
        });
    }

    /**
     * Create a group conversation owned by the authenticated user.
     *
     * @param  array<int, int>  $memberIds
     */
    public function createGroup(User $owner, string $name, array $memberIds): Conversation
    {
        $initialMembers = User::query()
            ->whereIn('id', $memberIds)
            ->where('is_active', true)
            ->whereNull('deleted_at')
            ->get();

        // A block in either direction stops group creation for that pair,
        // whether the blocked user is the owner or another initial member.
        $candidates = collect([$owner])->merge($initialMembers);

        foreach ($candidates as $index => $candidate) {
            foreach ($candidates->slice($index + 1) as $other) {
                if ($candidate->id !== $other->id && $this->matching->isBlockedBetween($candidate, $other)) {
                    abort(403, 'Pengguna yang diblokir tidak dapat ditambahkan ke grup.');
                }
            }
        }

        return DB::transaction(function () use ($owner, $name, $initialMembers): Conversation {
            $conversation = Conversation::create([
                'type' => 'group',
                'name' => $name,
                'created_by_id' => $owner->id,
            ]);

            $this->restoreMembership($conversation, $owner, 'owner');

            $system = $this->createSystemMessage(
                $conversation,
                null,
                $owner->name.' membuat grup "'.$name.'".',
            );

            $this->setLastRead($conversation, $owner, $system->id);

            foreach ($initialMembers as $member) {
                $this->addMembershipWithoutEvent($conversation, $member, 'member', $system->id);
            }

            return $conversation;
        });
    }

    /**
     * Store a message for an active conversation member.
     *
     * @param  array{type: string, body?: string|null, story_id?: int|null, reply_to_id?: int|null}  $data
     */
    public function sendMessage(
        Conversation $conversation,
        User $sender,
        array $data,
        ?UploadedFile $image = null,
    ): Message {
        $this->ensureCanParticipate($conversation, $sender);

        $replyToId = isset($data['reply_to_id']) ? (int) $data['reply_to_id'] : null;

        if ($replyToId !== null) {
            $exists = Message::query()
                ->withTrashed()
                ->where('id', $replyToId)
                ->where('conversation_id', $conversation->id)
                ->exists();

            if (! $exists) {
                throw ValidationException::withMessages([
                    'reply_to_id' => 'Pesan yang dibalas harus berasal dari percakapan ini.',
                ]);
            }
        }

        if ($data['type'] === 'story_reply') {
            $this->ensureStoryReplyIsAllowed($conversation, $sender, (int) $data['story_id']);
        }

        $mediaPath = $image?->store('chat/messages', 'private');

        try {
            return DB::transaction(function () use ($conversation, $sender, $data, $replyToId, $mediaPath): Message {
                $message = new Message([
                    'type' => $data['type'],
                    'body' => $data['body'] ?? null,
                    'media_path' => $mediaPath,
                    'story_id' => $data['story_id'] ?? null,
                    'reply_to_id' => $replyToId,
                ]);

                $message->conversation_id = $conversation->id;
                $message->sender_id = $sender->id;
                $message->save();

                $conversation->forceFill([
                    'last_message_id' => $message->id,
                    'last_message_at' => $message->created_at,
                ])->save();

                $this->setLastRead($conversation, $sender, $message->id);

                $others = ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->where('user_id', '!=', $sender->id)
                    ->whereNull('left_at')
                    ->get();
                $notif = app(NotificationService::class);
                foreach ($others as $om) {
                    $notif->notify(User::find($om->user_id), 'message', 'Pesan baru', 'Anda menerima pesan baru.', ['conversation_id' => $conversation->id], $sender->id);
                }

                return $message;
            });
        } catch (Throwable $exception) {
            if ($mediaPath !== null) {
                Storage::disk('private')->delete($mediaPath);
            }

            throw $exception;
        }
    }

    /**
     * Count unread messages for a membership.
     */
    public function unreadCount(Conversation $conversation, ConversationMember $membership, User $user): int
    {
        $query = Message::query()
            ->where('conversation_id', $conversation->id)
            ->where(function ($query) use ($user): void {
                $query->whereNull('sender_id')->orWhere('sender_id', '!=', $user->id);
            });

        if ($membership->last_read_message_id !== null) {
            $query->where('id', '>', $membership->last_read_message_id);
        } else {
            $query->where('created_at', '>=', $membership->joined_at);
        }

        return $query->count();
    }

    /**
     * Persist the read cursor for a conversation member.
     */
    public function markRead(Conversation $conversation, User $user, ?int $lastReadMessageId): ConversationMember
    {
        $membership = $this->membership($conversation, $user);

        abort_if($membership === null, 403, 'Anda bukan anggota percakapan ini.');

        $latestId = Message::query()
            ->where('conversation_id', $conversation->id)
            ->max('id');

        if ($lastReadMessageId !== null) {
            $belongsToConversation = Message::query()
                ->withTrashed()
                ->where('id', $lastReadMessageId)
                ->where('conversation_id', $conversation->id)
                ->exists();

            if (! $belongsToConversation) {
                throw ValidationException::withMessages([
                    'last_read_message_id' => 'Pesan harus berasal dari percakapan ini.',
                ]);
            }
        }

        $target = $lastReadMessageId ?? $latestId;

        ConversationMember::query()
            ->where('conversation_id', $conversation->id)
            ->where('user_id', $user->id)
            ->update([
                'last_read_message_id' => $target,
                'last_read_at' => now(),
            ]);

        return $this->membership($conversation, $user, true) ?? throw new \RuntimeException('Membership missing after mark read.');
    }

    /**
     * Soft delete a message and keep the conversation preview consistent.
     */
    public function deleteMessage(Message $message, User $actor): Message
    {
        $conversation = $message->conversation;
        $membership = $conversation ? $this->membership($conversation, $actor) : null;

        abort_if($membership === null, 403, 'Anda bukan anggota percakapan ini.');

        $isSender = $message->sender_id === $actor->id;
        $isGroupModerator = $conversation->type === 'group'
            && in_array($membership->role, ['admin', 'owner'], true);

        abort_unless($isSender || $isGroupModerator, 403, 'Anda tidak boleh menghapus pesan ini.');

        $deleted = DB::transaction(function () use ($message, $conversation): Message {
            $isLastMessage = $conversation->last_message_id === $message->id;

            $message->delete();

            if ($isLastMessage) {
                $latest = Message::query()
                    ->where('conversation_id', $conversation->id)
                    ->latest('id')
                    ->first();

                $conversation->forceFill([
                    'last_message_id' => $latest?->id,
                    'last_message_at' => $latest?->created_at,
                ])->save();
            }

            return $message;
        });

        $this->deleteMessageMediaIfUnreferenced($deleted);

        return $deleted;
    }

    /**
     * Delete a deleted message's attachment when no non-trashed message
     * still references it. Only `chat/messages/` relative paths are
     * touched; missing files are tolerated.
     */
    private function deleteMessageMediaIfUnreferenced(Message $message): void
    {
        $path = $message->media_path;

        if (! is_string($path) || $path === '' || $path !== trim($path)
            || str_contains($path, '\\') || str_contains($path, "\0") || str_contains($path, '..')
            || ! str_starts_with($path, 'chat/messages/')) {
            return;
        }

        $stillReferenced = Message::query()
            ->where('media_path', $path)
            ->whereKeyNot($message->getKey())
            ->whereNull('deleted_at')
            ->exists();

        if ($stillReferenced) {
            return;
        }

        foreach (['private', 'public'] as $disk) {
            Storage::disk($disk)->delete($path);
        }
    }

    /**
     * Add users to a group conversation. Requires an admin or owner.
     *
     * @param  array<int, int>  $userIds
     * @return array<int, User>
     */
    public function addMembers(Conversation $conversation, User $actor, array $userIds): array
    {
        $this->ensureGroup($conversation);

        $membership = $this->membership($conversation, $actor);

        abort_if($membership === null, 403, 'Anda bukan anggota percakapan ini.');
        abort_unless(
            in_array($membership->role, ['admin', 'owner'], true),
            403,
            'Hanya admin atau owner yang dapat menambahkan anggota.',
        );

        return DB::transaction(function () use ($conversation, $actor, $userIds): array {
            $added = [];

            foreach (User::query()->whereIn('id', $userIds)->get() as $user) {
                if ($user->id === $actor->id) {
                    continue;
                }

                // Blocks are bidirectional: a candidate blocked with the
                // actor or with any active group member cannot be added
                // through this endpoint either.
                $activeMemberIds = ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->whereNull('left_at')
                    ->where('user_id', '!=', $user->id)
                    ->pluck('user_id');

                foreach ($activeMemberIds as $activeMemberId) {
                    $activeMember = User::query()->find($activeMemberId);

                    abort_if(
                        $activeMember !== null && $this->matching->isBlockedBetween($user, $activeMember),
                        403,
                        'Pengguna yang diblokir tidak dapat ditambahkan ke grup.',
                    );
                }

                foreach ($added as $addedUser) {
                    abort_if(
                        $this->matching->isBlockedBetween($user, $addedUser),
                        403,
                        'Pengguna yang diblokir tidak dapat ditambahkan ke grup.',
                    );
                }

                $existing = $this->membership($conversation, $user, false);

                if ($existing !== null && $existing->left_at === null) {
                    continue;
                }

                $this->addMembershipWithoutEvent(
                    $conversation,
                    $user,
                    'member',
                    $conversation->last_message_id,
                );

                $added[] = $user;
            }

            if ($added !== []) {
                $names = implode(', ', array_map(fn (User $user): string => $user->name, $added));

                $system = $this->createSystemMessage(
                    $conversation,
                    $actor,
                    $actor->name.' menambahkan '.$names.' ke grup.',
                );

                ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->whereIn('user_id', array_map(fn (User $user): int => $user->id, $added))
                    ->update([
                        'last_read_message_id' => $system->id,
                        'last_read_at' => now(),
                    ]);
            }

            return $added;
        });
    }

    /**
     * Remove a member, or let a member leave the group.
     */
    public function removeMember(Conversation $conversation, User $actor, User $target): ConversationMember
    {
        $this->ensureGroup($conversation);

        $actorMembership = $this->membership($conversation, $actor);
        $targetMembership = $this->membership($conversation, $target, false);

        abort_if($actorMembership === null, 403, 'Anda bukan anggota percakapan ini.');
        abort_if($targetMembership === null, 404, 'Pengguna bukan anggota grup ini.');
        abort_if($targetMembership->left_at !== null, 404, 'Pengguna sudah keluar dari grup ini.');

        $isSelf = $actor->id === $target->id;

        if ($isSelf) {
            abort_if(
                $targetMembership->role === 'owner',
                422,
                'Owner harus memindahkan kepemilikan grup sebelum keluar.',
            );
        } else {
            $allowed = match ($actorMembership->role) {
                'owner' => $targetMembership->role !== 'owner',
                'admin' => $targetMembership->role === 'member',
                default => false,
            };

            abort_unless($allowed, 403, 'Anda tidak boleh mengeluarkan anggota ini.');
        }

        return DB::transaction(function () use ($conversation, $actor, $target, $isSelf): ConversationMember {
            ConversationMember::query()
                ->where('conversation_id', $conversation->id)
                ->where('user_id', $target->id)
                ->update(['left_at' => now(), 'updated_at' => now()]);

            $this->createSystemMessage(
                $conversation,
                $actor,
                $isSelf
                    ? $target->name.' keluar dari grup.'
                    : $actor->name.' mengeluarkan '.$target->name.' dari grup.',
            );

            return $this->membership($conversation, $target, false);
        });
    }

    /**
     * Change a member role, or transfer group ownership.
     */
    public function changeMemberRole(
        Conversation $conversation,
        User $actor,
        User $target,
        string $role,
    ): ConversationMember {
        $this->ensureGroup($conversation);

        $actorMembership = $this->membership($conversation, $actor);
        $targetMembership = $this->membership($conversation, $target, false);

        abort_if($actorMembership === null, 403, 'Anda bukan anggota percakapan ini.');
        abort_unless($actorMembership->role === 'owner', 403, 'Hanya owner yang dapat mengubah peran anggota.');
        abort_if($targetMembership === null || $targetMembership->left_at !== null, 404, 'Pengguna bukan anggota aktif grup ini.');

        if ($role === 'owner') {
            abort_if($target->id === $actor->id, 422, 'Kepemilikan sudah dipegang oleh Anda.');
        } else {
            abort_if($target->id === $actor->id, 422, 'Gunakan transfer kepemilikan untuk mengubah peran owner.');
        }

        return DB::transaction(function () use ($conversation, $actor, $target, $role): ConversationMember {
            if ($role === 'owner') {
                ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->where('user_id', $actor->id)
                    ->update(['role' => 'admin']);

                ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->where('user_id', $target->id)
                    ->update(['role' => 'owner']);

                $this->createSystemMessage(
                    $conversation,
                    $actor,
                    $actor->name.' memindahkan kepemilikan grup kepada '.$target->name.'.',
                );
            } else {
                ConversationMember::query()
                    ->where('conversation_id', $conversation->id)
                    ->where('user_id', $target->id)
                    ->update(['role' => $role]);

                $this->createSystemMessage(
                    $conversation,
                    $actor,
                    $actor->name.' mengubah peran '.$target->name.' menjadi '.$role.'.',
                );
            }

            return $this->membership($conversation, $target, false) ?? throw new \RuntimeException('Membership missing after role change.');
        });
    }

    /**
     * Create an application generated system message.
     */
    public function createSystemMessage(Conversation $conversation, ?User $actor, string $body): Message
    {
        $message = new Message([
            'type' => 'system',
            'body' => $body,
        ]);

        $message->conversation_id = $conversation->id;
        $message->sender_id = null;
        $message->save();

        $conversation->forceFill([
            'last_message_id' => $message->id,
            'last_message_at' => $message->created_at,
        ])->save();

        return $message;
    }

    /**
     * Ensure the user may read and write in the conversation.
     */
    public function ensureCanParticipate(Conversation $conversation, User $user): ConversationMember
    {
        $membership = $this->membership($conversation, $user);

        abort_if($membership === null, 403, 'Anda bukan anggota percakapan ini.');

        if ($conversation->type === 'direct') {
            $other = $this->otherUser($conversation, $user);

            if ($other !== null) {
                $this->ensureNotBlocked($user, $other);
                $other->loadMissing('settings');
                $allow = $other->settings?->allow_messages ?? 'everyone';
                if ($allow === 'nobody') {
                    abort(403, 'Pengguna ini tidak menerima pesan.');
                }
                if ($allow === 'matches') {
                    $hasMatch = MatchModel::query()
                        ->where(function ($q) use ($user, $other) {
                            $q->where('user_low_id', min($user->id, $other->id))
                                ->where('user_high_id', max($user->id, $other->id));
                        })
                        ->where('status', 'active')
                        ->exists();
                    if (! $hasMatch) {
                        abort(403, 'Anda hanya dapat mengirim pesan ke pengguna yang sudah match.');
                    }
                }
            }
        }

        return $membership;
    }

    /**
     * Ensure no block exists in either direction between two users.
     */
    public function ensureNotBlocked(User $first, User $second): void
    {
        abort_if(
            $this->matching->isBlockedBetween($first, $second),
            403,
            'Interaksi tidak diizinkan.',
        );
    }

    /**
     * Create or reactivate a membership without touching an active one.
     */
    private function restoreMembership(Conversation $conversation, User $user, string $role): ConversationMember
    {
        $membership = $this->membership($conversation, $user, false);

        if ($membership === null) {
            return $this->addMembershipWithoutEvent(
                $conversation,
                $user,
                $role,
                $conversation->last_message_id,
            );
        }

        if ($membership->left_at !== null) {
            $membership->forceFill([
                'role' => $role,
                'left_at' => null,
                'last_read_message_id' => $conversation->last_message_id,
                'last_read_at' => now(),
            ])->save();
        }

        return $membership;
    }

    private function addMembershipWithoutEvent(
        Conversation $conversation,
        User $user,
        string $role,
        ?int $lastReadMessageId,
    ): ConversationMember {
        ConversationMember::query()->updateOrInsert(
            [
                'conversation_id' => $conversation->id,
                'user_id' => $user->id,
            ],
            [
                'role' => $role,
                'joined_at' => now(),
                'left_at' => null,
                'last_read_message_id' => $lastReadMessageId,
                'last_read_at' => now(),
                'is_favorite' => false,
                'is_muted' => false,
                'muted_until' => null,
                'updated_at' => now(),
                'created_at' => now(),
            ],
        );

        return $this->membership($conversation, $user, false);
    }

    private function setLastRead(Conversation $conversation, User $user, int $messageId): void
    {
        ConversationMember::query()
            ->where('conversation_id', $conversation->id)
            ->where('user_id', $user->id)
            ->update([
                'last_read_message_id' => $messageId,
                'last_read_at' => now(),
            ]);
    }

    private function ensureGroup(Conversation $conversation): void
    {
        abort_if(
            $conversation->type !== 'group',
            422,
            'Operasi ini hanya berlaku untuk percakapan grup.',
        );
    }

    private function ensureStoryReplyIsAllowed(Conversation $conversation, User $sender, int $storyId): void
    {
        abort_if(
            $conversation->type !== 'direct',
            422,
            'Balasan story hanya dapat dikirim melalui percakapan pribadi.',
        );

        $story = Story::query()->with('user.settings')->find($storyId);

        if ($story === null) {
            throw ValidationException::withMessages([
                'story_id' => 'Story tidak ditemukan.',
            ]);
        }

        $other = $this->otherUser($conversation, $sender);

        if ($other === null || $story->user_id !== $other->id) {
            throw ValidationException::withMessages([
                'story_id' => 'Story harus milik lawan bicara pada percakapan ini.',
            ]);
        }

        if ($story->user && $story->user->settings && $story->user->settings->allow_story_replies === false) {
            throw ValidationException::withMessages([
                'story_id' => 'Pemilik story tidak mengizinkan balasan.',
            ]);
        }

        if (Gate::forUser($sender)->denies('view', $story)) {
            throw ValidationException::withMessages([
                'story_id' => 'Story tidak dapat diakses.',
            ]);
        }
    }
}
