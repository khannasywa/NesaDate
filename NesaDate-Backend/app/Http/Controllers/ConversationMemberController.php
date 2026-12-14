<?php

namespace App\Http\Controllers;

use App\Http\Requests\AddConversationMembersRequest;
use App\Http\Requests\UpdateConversationMemberRequest;
use App\Http\Resources\ConversationMemberResource;
use App\Http\Resources\ConversationResource;
use App\Models\Conversation;
use App\Models\User;
use App\Services\ChatService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ConversationMemberController extends Controller
{
    public function __construct(private readonly ChatService $chat) {}

    /**
     * Add one or more members to a group. Admin or owner only.
     */
    public function store(
        AddConversationMembersRequest $request,
        Conversation $conversation,
    ): JsonResponse {
        Gate::authorize('manageMembers', $conversation);

        $user = $request->user();

        $added = $this->chat->addMembers(
            $conversation,
            $user,
            $request->validated('user_ids'),
        );

        $conversation = $this->loadConversation($conversation, $user);

        return response()->json([
            'message' => 'Anggota ditambahkan.',
            'added' => count($added),
            'data' => new ConversationResource($conversation),
        ], 201);
    }

    /**
     * Promote, demote or transfer ownership of a group member. Owner only.
     */
    public function update(
        UpdateConversationMemberRequest $request,
        Conversation $conversation,
        int $userId,
    ): JsonResponse {
        Gate::authorize('updateRoles', $conversation);

        $member = User::query()->findOrFail($userId);

        $membership = $this->chat->changeMemberRole(
            $conversation,
            $request->user(),
            $member,
            $request->validated('role'),
        );

        $membership->load(['user.profile.campus', 'user.profile.interests']);

        return response()->json([
            'message' => 'Peran anggota diperbarui.',
            'data' => new ConversationMemberResource($membership),
        ]);
    }

    /**
     * Remove a member from a group, or leave the group.
     */
    public function destroy(
        Request $request,
        Conversation $conversation,
        int $userId,
    ): JsonResponse {
        $actor = $request->user();
        $member = User::query()->findOrFail($userId);

        if ($actor->id === $member->id) {
            Gate::authorize('view', $conversation);
        } else {
            Gate::authorize('manageMembers', $conversation);
        }

        $membership = $this->chat->removeMember($conversation, $actor, $member);

        return response()->json([
            'message' => $actor->id === $member->id
                ? 'Keluar dari grup.'
                : 'Anggota dikeluarkan.',
            'data' => new ConversationMemberResource(
                $membership->load(['user.profile.campus', 'user.profile.interests', 'user.profile.user.settings']),
            ),
        ]);
    }

    private function loadConversation(Conversation $conversation, User $user): Conversation
    {
        $conversation->load([
            'members.profile.campus',
            'members.profile.interests',
            'members.profile.user.settings',
            'lastMessage.sender.profile.campus',
            'lastMessage.sender.profile.interests',
            'lastMessage.sender.profile.user.settings',
        ]);

        $membership = $conversation->members->firstWhere('id', $user->id)?->pivot;

        $conversation->setAttribute(
            'unread_count',
            $membership === null ? 0 : $this->chat->unreadCount($conversation, $membership, $user),
        );

        return $conversation;
    }
}
