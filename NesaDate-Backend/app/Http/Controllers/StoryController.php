<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\ResolvesPagination;
use App\Http\Requests\StoreStoryRequest;
use App\Http\Resources\PublicProfileResource;
use App\Http\Resources\StoryResource;
use App\Models\Story;
use App\Services\StoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Pagination\LengthAwarePaginator;
use Illuminate\Support\Facades\Gate;

class StoryController extends Controller
{
    use ResolvesPagination;

    public function __construct(private readonly StoryService $stories) {}

    /**
     * Return the stories visible to the authenticated user.
     */
    public function feed(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();

        $stories = $this->stories->feedQuery($user)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->paginate($this->perPage($request));

        $this->stories->decorateCollection($stories->getCollection(), $user);

        return StoryResource::collection($stories);
    }

    /**
     * Upload a photo or video story that expires in 24 hours.
     */
    public function store(StoreStoryRequest $request): JsonResponse
    {
        $user = $request->user();
        $file = $request->file('media');

        $mediaType = str_starts_with((string) $file->getMimeType(), 'video/')
            ? 'video'
            : 'image';

        $story = $this->stories->store($user, $file, [
            'media_type' => $mediaType,
            'caption' => $request->validated('caption'),
            'duration_seconds' => $request->validated('duration_seconds'),
            'visibility' => $request->validated('visibility'),
        ]);

        $story->load('user.profile.campus');
        $this->stories->decorate($story, $user);

        return response()->json([
            'message' => 'Story dibuat.',
            'data' => new StoryResource($story),
        ], 201);
    }

    /**
     * Show a single story when visibility allows it.
     */
    public function show(Request $request, Story $story): StoryResource
    {
        Gate::authorize('view', $story);

        $story->load('user.profile.campus');
        $this->stories->decorate($story, $request->user());

        return new StoryResource($story);
    }

    /**
     * Record a unique view.
     */
    public function view(Request $request, Story $story): JsonResponse
    {
        Gate::authorize('view', $story);

        $user = $request->user();
        $recorded = $this->stories->recordView($story, $user);

        return response()->json([
            'message' => $recorded ? 'Story dilihat.' : 'Story sudah pernah dilihat.',
            'viewed' => $recorded,
            'views_count' => $story->viewers()->count(),
        ]);
    }

    /**
     * List who viewed a story. Owner-only: viewer identities are the
     * owner's private engagement data.
     */
    public function viewers(Request $request, Story $story): AnonymousResourceCollection
    {
        Gate::authorize('delete', $story);

        $viewers = $story->viewers()
            ->with(['profile.campus', 'profile.interests', 'profile.user.settings'])
            ->orderByDesc('story_views.viewed_at')
            ->paginate($this->perPage($request));

        $profiles = $viewers->getCollection()
            ->map(fn ($viewer) => $viewer->profile)
            ->filter();

        return PublicProfileResource::collection(
            new LengthAwarePaginator(
                $profiles->values(),
                $viewers->total(),
                $viewers->perPage(),
                $viewers->currentPage(),
                ['path' => $request->url()],
            ),
        );
    }

    /**
     * Like a story. Likes are idempotent.
     */
    public function like(Request $request, Story $story): JsonResponse
    {
        Gate::authorize('interact', $story);

        $created = $this->stories->like($story, $request->user());

        return response()->json([
            'message' => $created ? 'Story disukai.' : 'Story sudah disukai.',
            'liked' => true,
            'likes_count' => $story->likes()->count(),
        ], $created ? 201 : 200);
    }

    /**
     * Remove a like. The operation is idempotent.
     */
    public function unlike(Request $request, Story $story): JsonResponse
    {
        Gate::authorize('view', $story);

        $this->stories->unlike($story, $request->user());

        return response()->json([
            'message' => 'Like dihapus.',
            'liked' => false,
            'likes_count' => $story->likes()->count(),
        ]);
    }

    /**
     * Soft delete a story owned by the authenticated user.
     */
    public function destroy(Request $request, Story $story): JsonResponse
    {
        Gate::authorize('delete', $story);

        $story->delete();
        $this->stories->deleteStoryMediaIfUnreferenced($story);

        return response()->json([
            'message' => 'Story dihapus.',
            'data' => [
                'id' => $story->id,
                'deleted_at' => $story->deleted_at?->toIso8601String(),
            ],
        ]);
    }
}
