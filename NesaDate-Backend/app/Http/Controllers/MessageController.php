<?php

namespace App\Http\Controllers;

use App\Http\Requests\SendMessageRequest;
use App\Http\Resources\MessageResource;
use App\Models\Conversation;
use App\Models\Message;
use App\Services\ChatService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;

class MessageController extends Controller
{
    public function __construct(private readonly ChatService $chat) {}

    /**
     * Paginate the visible messages of a conversation, newest page first.
     */
    public function index(Request $request, Conversation $conversation): AnonymousResourceCollection
    {
        Gate::authorize('view', $conversation);

        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
            'before_id' => ['sometimes', 'integer', 'min:1'],
        ]);

        $perPage = (int) ($validated['per_page'] ?? 30);

        $query = Message::query()
            ->where('conversation_id', $conversation->id)
            ->with($this->messageRelations())
            ->orderByDesc('id');

        if (isset($validated['before_id'])) {
            $query->where('id', '<', $validated['before_id']);
        }

        $messages = $query->limit($perPage + 1)->get();
        $hasMore = $messages->count() > $perPage;

        $messages = $messages->take($perPage)->reverse()->values();

        return MessageResource::collection($messages)->additional([
            'meta' => [
                'per_page' => $perPage,
                'has_more' => $hasMore,
                'next_before_id' => $hasMore ? $messages->first()?->id : null,
            ],
        ]);
    }

    /**
     * Send a text, image or story reply message.
     */
    public function store(SendMessageRequest $request, Conversation $conversation): JsonResponse
    {
        Gate::authorize('send', $conversation);

        $message = $this->chat->sendMessage(
            $conversation,
            $request->user(),
            [
                'type' => $request->validated('type'),
                'body' => $request->validated('body'),
                'story_id' => $request->validated('story_id'),
                'reply_to_id' => $request->validated('reply_to_id'),
            ],
            $request->file('image'),
        );

        $message->load($this->messageRelations());

        return response()->json([
            'message' => 'Pesan terkirim.',
            'data' => new MessageResource($message),
        ], 201);
    }

    /**
     * Soft delete a message.
     */
    public function destroy(Request $request, Message $message): JsonResponse
    {
        $conversation = $message->conversation;

        abort_if($conversation === null, 404, 'Percakapan tidak ditemukan.');

        Gate::authorize('deleteMessage', [$conversation, $message]);

        $this->chat->deleteMessage($message, $request->user());

        return response()->json([
            'message' => 'Pesan dihapus.',
            'data' => [
                'id' => $message->id,
                'deleted_at' => $message->deleted_at?->toIso8601String(),
            ],
        ]);
    }

    /**
     * @return array<int, string>
     */
    private function messageRelations(): array
    {
        return [
            'sender.profile.campus',
            'sender.profile.interests',
            'sender.profile.user.settings',
            'replyTo',
            'story',
        ];
    }
}
