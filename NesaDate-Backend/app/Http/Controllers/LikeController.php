<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Requests\TargetUserRequest;
use App\Http\Resources\LikeResource;
use App\Http\Resources\MatchResource;
use App\Models\Like;
use App\Models\MatchModel;
use App\Models\User;
use App\Services\MatchingService;
use App\Services\NotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class LikeController extends Controller
{
    use ResolvesPagination;

    public function __construct(private readonly MatchingService $matching, private readonly NotificationService $notifications) {}

    /**
     * Send a like to another user.
     */
    public function store(TargetUserRequest $request): JsonResponse
    {
        $sender = $request->user();
        $receiver = User::findOrFail($request->validated('user_id'));

        abort_if(
            $this->matching->isBlockedBetween($sender, $receiver),
            403,
            'Interaksi tidak diizinkan.',
        );

        $result = $this->matching->like($sender, $receiver);

        if ($result['created']) {
            if ($result['match'] !== null) {
                $this->notifications->notify($receiver, 'match', 'Match baru', $sender->name.' dan kamu match.', ['match_id' => $result['match']->id], $sender->id);
                $this->notifications->notify($sender, 'match', 'Match baru', $receiver->name.' dan kamu match.', ['match_id' => $result['match']->id], $receiver->id);
            } else {
                $this->notifications->notify($receiver, 'like', 'Like diterima', ($sender->profile->nickname ?? $sender->name).' menyukai kamu.', ['from_user_id' => $sender->id], $sender->id);
            }
        }

        return response()->json([
            'message' => $result['match'] !== null
                ? 'Like terkirim dan match tercipta.'
                : 'Like terkirim.',
            'matched' => $result['match'] !== null,
            'data' => new LikeResource(
                $result['like']->load(['receiver.profile.campus', 'receiver.profile.interests', 'receiver.profile.user.settings']),
            ),
            'match' => $result['match'] !== null
                ? new MatchResource($this->loadMatchProfiles($result['match']))
                : null,
        ], $result['created'] ? 201 : 200);
    }

    /**
     * List likes sent by the authenticated user.
     */
    public function sent(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();

        $likes = Like::query()
            ->active()
            ->where('sender_id', $user->id)
            ->whereNotIn('receiver_id', $this->matching->blockedUserIdsFor($user))
            ->with(['receiver.profile.campus', 'receiver.profile.interests', 'receiver.profile.user.settings'])
            ->latest('id')
            ->paginate($this->perPage($request));

        return LikeResource::collection($likes);
    }

    /**
     * List likes received by the authenticated user.
     */
    public function received(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();

        $likes = Like::query()
            ->active()
            ->where('receiver_id', $user->id)
            ->whereNotIn('sender_id', $this->matching->blockedUserIdsFor($user))
            ->with(['sender.profile.campus', 'sender.profile.interests', 'sender.profile.user.settings'])
            ->latest('id')
            ->paginate($this->perPage($request));

        $senderIds = $likes->getCollection()->pluck('sender_id');

        $likedBackIds = Like::query()
            ->active()
            ->where('sender_id', $user->id)
            ->whereIn('receiver_id', $senderIds)
            ->pluck('receiver_id')
            ->all();

        $likes->getCollection()->each(function (Like $like) use ($likedBackIds): void {
            $like->liked_back = in_array($like->sender_id, $likedBackIds, true);
        });

        return LikeResource::collection($likes);
    }

    private function loadMatchProfiles(MatchModel $match): MatchModel
    {
        return $match->load([
            'userLow.profile.campus',
            'userLow.profile.interests',
            'userLow.profile.user.settings',
            'userHigh.profile.campus',
            'userHigh.profile.interests',
            'userHigh.profile.user.settings',
        ]);
    }
}
