<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Resources\MatchResource;
use App\Models\MatchModel;
use App\Services\MatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class MatchController extends Controller
{
    use ResolvesPagination;

    public function __construct(private readonly MatchingService $matching) {}

    /**
     * List the authenticated user's active matches.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();

        $matches = MatchModel::query()
            ->active()
            ->where(function ($query) use ($user): void {
                $query->where('user_low_id', $user->id)
                    ->orWhere('user_high_id', $user->id);
            })
            ->with($this->profileRelations())
            ->latest('matched_at')
            ->latest('id')
            ->paginate($this->perPage($request));

        return MatchResource::collection($matches);
    }

    /**
     * Unmatch an active match. The same row is reused for a future re-match.
     */
    public function destroy(Request $request, MatchModel $match): JsonResponse
    {
        $user = $request->user();

        abort_unless(
            in_array($user->id, [$match->user_low_id, $match->user_high_id], true),
            403,
            'Anda bukan bagian dari match ini.',
        );

        $match = $this->matching->unmatch($match, $user);
        $match->load($this->profileRelations());

        return response()->json([
            'message' => 'Unmatch berhasil.',
            'data' => new MatchResource($match),
        ]);
    }

    /**
     * @return array<int, string>
     */
    private function profileRelations(): array
    {
        return [
            'userLow.profile.campus',
            'userLow.profile.interests',
            'userLow.profile.user.settings',
            'userHigh.profile.campus',
            'userHigh.profile.interests',
            'userHigh.profile.user.settings',
        ];
    }
}
