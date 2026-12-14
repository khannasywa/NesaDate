<?php

namespace App\Http\Controllers;

use App\Http\Resources\PublicProfileResource;
use App\Models\MatchModel;
use App\Models\Pass;
use App\Models\Profile;
use App\Services\MatchingService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Collection;

class DiscoverController extends Controller
{
    public function __construct(private readonly MatchingService $matching) {}

    /**
     * Return discoverable profiles filtered by the viewer's preferences.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $viewer = $request->user();
        $viewer->loadMissing('profile');
        $viewerProfile = $viewer->profile;

        $blockedIds = $this->matching->blockedUserIdsFor($viewer);
        $passedIds = Pass::query()
            ->where('user_id', $viewer->id)
            ->pluck('passed_user_id');
        $matchedIds = $this->activeMatchPartnerIds($viewer->id);

        $query = Profile::query()
            ->select('profiles.*')
            ->join('users', 'users.id', '=', 'profiles.user_id')
            ->leftJoin('user_settings', 'user_settings.user_id', '=', 'profiles.user_id')
            ->with(['campus', 'interests', 'user.settings'])
            ->where('users.is_active', true)
            ->whereNull('users.deleted_at')
            ->whereNotNull('profiles.profile_completed_at')
            ->where('profiles.is_discoverable', true)
            ->whereNotNull('profiles.gender')
            ->where('profiles.user_id', '!=', $viewer->id)
            ->whereNotIn('profiles.user_id', $blockedIds)
            ->whereNotIn('profiles.user_id', $passedIds);

        // profile_visibility enforcement (default to 'campus' if no settings row)
        $viewerCampusId = $viewerProfile?->campus_id;
        $matchedIdsArray = $matchedIds->all();
        $query->where(function ($q) use ($viewerCampusId, $matchedIdsArray) {
            // Already-matched users are excluded from discovery, except when
            // their profile is visible to matches only — that branch below
            // requires an active match, so it stays reachable.
            $q->where(function ($q0) use ($matchedIdsArray) {
                $q0->whereNotIn('profiles.user_id', $matchedIdsArray)
                    ->orWhere('user_settings.profile_visibility', 'matches');
            })
                ->where(function ($q) use ($viewerCampusId, $matchedIdsArray) {
                    $q->where('user_settings.profile_visibility', 'public')
                        ->orWhere(function ($q2) use ($viewerCampusId) {
                            $q2->where(function ($q3) {
                                $q3->where('user_settings.profile_visibility', 'campus')
                                    ->orWhereNull('user_settings.profile_visibility');
                            })
                                ->where(function ($q3) use ($viewerCampusId) {
                                    // Same campus when both are known; when both
                                    // are unknown this matches the permissive
                                    // PublicProfileResource campus fallback.
                                    if ($viewerCampusId === null) {
                                        $q3->whereNull('profiles.campus_id');
                                    } else {
                                        $q3->where('profiles.campus_id', $viewerCampusId);
                                    }
                                });
                        })
                        ->orWhere(function ($q2) use ($matchedIdsArray) {
                            $q2->where('user_settings.profile_visibility', 'matches')
                                ->whereIn('profiles.user_id', $matchedIdsArray);
                        });
                });
            // private is excluded (not matched above)
        });

        if ($viewerProfile?->gender !== null) {
            $viewerGender = $viewerProfile->gender;
            $viewerPreference = $viewerProfile->connection_preference ?? 'everyone';

            if ($viewerPreference !== 'everyone') {
                $query->where('profiles.gender', $viewerPreference);
            }

            $query->where(function ($query) use ($viewerGender): void {
                $query->where('profiles.connection_preference', 'everyone')
                    ->orWhere('profiles.connection_preference', $viewerGender);
            });
        }

        $profiles = $query
            ->orderByDesc('profiles.updated_at')
            ->orderByDesc('profiles.user_id')
            ->paginate((int) ($validated['per_page'] ?? 15));

        return PublicProfileResource::collection($profiles);
    }

    /**
     * @return Collection<int, int>
     */
    private function activeMatchPartnerIds(int $userId): Collection
    {
        return MatchModel::query()
            ->active()
            ->where(function ($query) use ($userId): void {
                $query->where('user_low_id', $userId)
                    ->orWhere('user_high_id', $userId);
            })
            ->get(['user_low_id', 'user_high_id'])
            ->map(fn (MatchModel $match): int => $match->user_low_id === $userId
                ? $match->user_high_id
                : $match->user_low_id)
            ->unique()
            ->values();
    }
}
