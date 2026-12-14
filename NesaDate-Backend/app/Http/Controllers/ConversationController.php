<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Requests\CreateGroupConversationRequest;
use App\Http\Requests\MarkConversationReadRequest;
use App\Http\Requests\OpenDirectConversationRequest;
use App\Http\Resources\ConversationResource;
use App\Models\Conversation;
use App\Models\User;
use App\Services\ChatService;
use App\Services\MatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;

class ConversationController extends Controller
{
    use ResolvesPagination;

    public function __construct(
        private readonly ChatService $chat,
        private readonly MatchingService $matching,
    ) {}

    /**
     * List every conversation the authenticated user is still part of.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();
        $blockedKeys = $this->blockedDirectKeys($user);

        $conversations = Conversation::query()
            ->whereHas('members', function ($query) use ($user): void {
                $query->where('users.id', $user->id)
                    ->whereNull('conversation_members.left_at');
            })
            ->when($blockedKeys !== [], function ($query) use ($blockedKeys): void {
                $query->where(function ($query) use ($blockedKeys): void {
                    $query->where('type', '!=', 'direct')
                        ->orWhereNotIn('direct_key', $blockedKeys);
                });
            })
            ->with($this->conversationRelations())
            ->orderByRaw('COALESCE(conversations.last_message_at, conversations.created_at) DESC')
            ->orderByDesc('conversations.id')
            ->paginate($this->perPage($request));

        $conversations->getCollection()->each(function (Conversation $conversation) use ($user): void {
            $this->attachUnreadCount($conversation, $user);
        });

        return ConversationResource::collection($conversations);
    }

    /**
     * Open or reuse the canonical direct conversation with another user.
     */
    public function storeDirect(OpenDirectConversationRequest $request): JsonResponse
    {
        $user = $request->user();
        $target = User::query()->findOrFail($request->validated('user_id'));

        $conversation = $this->chat->openDirect($user, $target);
        $created = $conversation->wasRecentlyCreated;

        $conversation = $this->loadConversation($conversation, $user);

        return response()->json([
            'message' => $created
                ? 'Percakapan dibuat.'
                : 'Percakapan sudah ada.',
            'data' => new ConversationResource($conversation),
        ], $created ? 201 : 200);
    }

    /**
     * Create a group conversation owned by the authenticated user.
     */
    public function storeGroup(CreateGroupConversationRequest $request): JsonResponse
    {
        $user = $request->user();

        $conversation = $this->chat->createGroup(
            $user,
            $request->validated('name'),
            $request->validated('member_ids') ?? [],
        );

        $conversation = $this->loadConversation($conversation, $user);

        return response()->json([
            'message' => 'Grup dibuat.',
            'data' => new ConversationResource($conversation),
        ], 201);
    }

    /**
     * Show a single conversation to one of its members.
     */
    public function show(Request $request, Conversation $conversation): ConversationResource
    {
        Gate::authorize('view', $conversation);

        return new ConversationResource(
            $this->loadConversation($conversation, $request->user()),
        );
    }

    /**
     * Update the authenticated user's read cursor.
     */
    public function markRead(
        MarkConversationReadRequest $request,
        Conversation $conversation,
    ): ConversationResource {
        Gate::authorize('view', $conversation);

        $user = $request->user();

        $this->chat->markRead(
            $conversation,
            $user,
            $request->validated('last_read_message_id'),
        );

        return new ConversationResource(
            $this->loadConversation($conversation, $user),
        );
    }

    private function loadConversation(Conversation $conversation, User $user): Conversation
    {
        $conversation->load($this->conversationRelations());

        $this->attachUnreadCount($conversation, $user);

        return $conversation;
    }

    private function attachUnreadCount(Conversation $conversation, User $user): void
    {
        $membership = $conversation->members->firstWhere('id', $user->id)?->pivot;

        $conversation->setAttribute(
            'unread_count',
            $membership === null ? 0 : $this->chat->unreadCount($conversation, $membership, $user),
        );
    }

    /**
     * @return array<int, string>
     */
    private function conversationRelations(): array
    {
        return [
            'members.profile.campus',
            'members.profile.interests',
            'members.profile.user.settings',
            'lastMessage.sender.profile.campus',
            'lastMessage.sender.profile.interests',
            'lastMessage.sender.profile.user.settings',
        ];
    }

    /**
     * Direct conversation keys that must be hidden because either side blocked.
     *
     * @return array<int, string>
     */
    private function blockedDirectKeys(User $user): array
    {
        return $this->matching->blockedUserIdsFor($user)
            ->map(fn (int $blockedId): string => $this->chat->directKeyFor($user->id, $blockedId))
            ->all();
    }
}
