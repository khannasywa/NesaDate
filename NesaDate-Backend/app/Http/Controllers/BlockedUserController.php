<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Requests\BlockUserRequest;
use App\Http\Resources\BlockedUserResource;
use App\Models\BlockedUser;
use App\Models\User;
use App\Services\MatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class BlockedUserController extends Controller
{
    use ResolvesPagination;

    public function __construct(private readonly MatchingService $matching) {}

    /**
     * List users blocked by the authenticated user.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $blocks = BlockedUser::query()
            ->where('blocker_id', $request->user()->id)
            ->with('blocked.profile')
            ->latest('id')
            ->paginate($this->perPage($request));

        return BlockedUserResource::collection($blocks);
    }

    /**
     * Block another user and stop every interaction in both directions.
     */
    public function store(BlockUserRequest $request): JsonResponse
    {
        $blocker = $request->user();
        $blocked = User::findOrFail($request->validated('user_id'));

        $result = $this->matching->block(
            $blocker,
            $blocked,
            $request->validated('reason'),
        );

        return response()->json([
            'message' => $result['created']
                ? 'Pengguna diblokir.'
                : 'Pengguna sudah diblokir.',
            'data' => new BlockedUserResource(
                $result['block']->load('blocked.profile'),
            ),
        ], $result['created'] ? 201 : 200);
    }

    /**
     * Remove a block previously created by the authenticated user.
     */
    public function destroy(Request $request, User $user): JsonResponse
    {
        BlockedUser::query()
            ->where('blocker_id', $request->user()->id)
            ->where('blocked_id', $user->id)
            ->delete();

        return response()->json([
            'message' => 'Blokir dibuka.',
        ]);
    }
}
