<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Requests\TargetUserRequest;
use App\Http\Resources\FavoriteResource;
use App\Models\Favorite;
use App\Models\User;
use App\Services\MatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class FavoriteController extends Controller
{
    use ResolvesPagination;

    public function __construct(private readonly MatchingService $matching) {}

    /**
     * List the authenticated user's favorites.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();

        $favorites = Favorite::query()
            ->where('user_id', $user->id)
            ->whereNotIn('favorite_user_id', $this->matching->blockedUserIdsFor($user))
            ->with(['favoriteUser.profile.campus', 'favoriteUser.profile.interests'])
            ->latest('id')
            ->paginate($this->perPage($request));

        return FavoriteResource::collection($favorites);
    }

    /**
     * Add another user to the authenticated user's favorites.
     */
    public function store(TargetUserRequest $request): JsonResponse
    {
        $user = $request->user();
        $target = User::findOrFail($request->validated('user_id'));

        abort_if(
            $this->matching->isBlockedBetween($user, $target),
            403,
            'Interaksi tidak diizinkan.',
        );

        $favorite = Favorite::firstOrCreate([
            'user_id' => $user->id,
            'favorite_user_id' => $target->id,
        ]);

        return response()->json([
            'message' => $favorite->wasRecentlyCreated
                ? 'Favorite disimpan.'
                : 'Pengguna sudah ada di favorite.',
            'data' => new FavoriteResource(
                $favorite->load(['favoriteUser.profile.campus', 'favoriteUser.profile.interests']),
            ),
        ], $favorite->wasRecentlyCreated ? 201 : 200);
    }

    /**
     * Remove another user from the authenticated user's favorites.
     */
    public function destroy(Request $request, User $user): JsonResponse
    {
        Favorite::query()
            ->where('user_id', $request->user()->id)
            ->where('favorite_user_id', $user->id)
            ->delete();

        return response()->json([
            'message' => 'Favorite dihapus.',
        ]);
    }
}
