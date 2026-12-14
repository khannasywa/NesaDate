<?php

namespace App\Services;

use App\Models\MatchModel;
use App\Models\Story;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Throwable;

class StoryService
{
    public function __construct(private readonly MatchingService $matching) {}

    /**
     * Store an uploaded story and keep the file only when the row is persisted.
     *
     * @param  array{media_type: string, caption?: string|null, duration_seconds?: int|null, visibility?: string|null}  $data
     */
    public function store(User $user, UploadedFile $file, array $data): Story
    {
        $mediaPath = $file->store('stories/'.$user->id, 'private');

        try {
            return Story::create([
                'user_id' => $user->id,
                'media_path' => $mediaPath,
                'media_type' => $data['media_type'],
                'caption' => $data['caption'] ?? null,
                'duration_seconds' => $data['duration_seconds'] ?? 5,
                'visibility' => $data['visibility'] ?? 'public',
                'expires_at' => now()->addHours(24),
            ]);
        } catch (Throwable $exception) {
            if ($mediaPath !== null) {
                Storage::disk('private')->delete($mediaPath);
            }

            throw $exception;
        }
    }

    /**
     * Delete a deleted story's media file when no non-trashed story still
     * references it. Path safety mirrors the cleanup command: only
     * `stories/` relative paths, never traversal/backslash/NUL paths.
     * Missing files are tolerated.
     */
    public function deleteStoryMediaIfUnreferenced(Story $story): void
    {
        $path = $story->media_path;

        if (! is_string($path) || $path === '' || $path !== trim($path)
            || str_contains($path, '\\') || str_contains($path, "\0") || str_contains($path, '..')
            || ! str_starts_with($path, 'stories/')) {
            return;
        }

        $stillReferenced = Story::query()
            ->where('media_path', $path)
            ->whereKeyNot($story->getKey())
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
     * Stories visible to the given viewer.
     */
    public function feedQuery(User $viewer): Builder
    {
        $blockedIds = $this->matching->blockedUserIdsFor($viewer);
        $matchedIds = $this->matchedUserIds($viewer);

        return Story::query()
            ->with(['user.profile'])
            ->active()
            ->whereNotIn('user_id', $blockedIds)
            ->where(function (Builder $query) use ($viewer, $matchedIds): void {
                $query->where('user_id', $viewer->id)
                    ->orWhere('visibility', 'public')
                    ->orWhere(function (Builder $query) use ($matchedIds): void {
                        $query->where('visibility', 'matches')
                            ->whereIn('user_id', $matchedIds);
                    });
            });
    }

    /**
     * Whether the viewer may see the story under its visibility rules.
     */
    public function isVisibleTo(Story $story, User $viewer): bool
    {
        if ($story->trashed() || $story->expires_at === null || $story->expires_at->isPast()) {
            return false;
        }

        if ($story->user_id === $viewer->id) {
            return true;
        }

        if ($this->matching->blockedUserIdsFor($viewer)->contains($story->user_id)) {
            return false;
        }

        return match ($story->visibility) {
            'public' => true,
            'matches' => $this->hasActiveMatch($viewer, $story->user_id),
            default => false,
        };
    }

    /**
     * Record a unique view for the story.
     */
    public function recordView(Story $story, User $viewer): bool
    {
        if ($story->user_id === $viewer->id) {
            return false;
        }

        $inserted = DB::table('story_views')->insertOrIgnore([
            'story_id' => $story->id,
            'viewer_id' => $viewer->id,
            'viewed_at' => now(),
        ]);

        return $inserted > 0;
    }

    public function like(Story $story, User $user): bool
    {
        abort_if($story->user_id === $user->id, 403, 'Anda tidak dapat menyukai story sendiri.');

        $inserted = DB::table('story_likes')->insertOrIgnore([
            'story_id' => $story->id,
            'user_id' => $user->id,
            'created_at' => now(),
        ]);

        return $inserted > 0;
    }

    public function unlike(Story $story, User $user): bool
    {
        return DB::table('story_likes')
            ->where('story_id', $story->id)
            ->where('user_id', $user->id)
            ->delete() > 0;
    }

    /**
     * Add engagement counters and viewer flags to a story.
     */
    public function decorate(Story $story, User $viewer): Story
    {
        $story->setAttribute('views_count', DB::table('story_views')->where('story_id', $story->id)->count());
        $story->setAttribute('likes_count', DB::table('story_likes')->where('story_id', $story->id)->count());
        $story->setAttribute('is_viewed', DB::table('story_views')
            ->where('story_id', $story->id)
            ->where('viewer_id', $viewer->id)
            ->exists());
        $story->setAttribute('is_liked', DB::table('story_likes')
            ->where('story_id', $story->id)
            ->where('user_id', $viewer->id)
            ->exists());

        return $story;
    }

    /**
     * Decorate a full page of stories with two batch queries.
     *
     * @param  Collection<int, Story>  $stories
     */
    public function decorateCollection(Collection $stories, User $viewer): void
    {
        if ($stories->isEmpty()) {
            return;
        }

        $storyIds = $stories->pluck('id')->all();

        $views = DB::table('story_views')
            ->whereIn('story_id', $storyIds)
            ->selectRaw('story_id, count(*) as aggregate')
            ->groupBy('story_id')
            ->pluck('aggregate', 'story_id');

        $likes = DB::table('story_likes')
            ->whereIn('story_id', $storyIds)
            ->selectRaw('story_id, count(*) as aggregate')
            ->groupBy('story_id')
            ->pluck('aggregate', 'story_id');

        $viewed = DB::table('story_views')
            ->where('viewer_id', $viewer->id)
            ->whereIn('story_id', $storyIds)
            ->pluck('story_id')
            ->flip();

        $liked = DB::table('story_likes')
            ->where('user_id', $viewer->id)
            ->whereIn('story_id', $storyIds)
            ->pluck('story_id')
            ->flip();

        foreach ($stories as $story) {
            $story->setAttribute('views_count', (int) ($views[$story->id] ?? 0));
            $story->setAttribute('likes_count', (int) ($likes[$story->id] ?? 0));
            $story->setAttribute('is_viewed', $viewed->has($story->id));
            $story->setAttribute('is_liked', $liked->has($story->id));
        }
    }

    private function hasActiveMatch(User $viewer, int $otherUserId): bool
    {
        return MatchModel::query()
            ->active()
            ->where(function (Builder $query) use ($viewer, $otherUserId): void {
                $query->where('user_low_id', min($viewer->id, $otherUserId))
                    ->where('user_high_id', max($viewer->id, $otherUserId));
            })
            ->exists();
    }

    /**
     * @return Collection<int, int>
     */
    private function matchedUserIds(User $viewer): Collection
    {
        return MatchModel::query()
            ->active()
            ->where(function (Builder $query) use ($viewer): void {
                $query->where('user_low_id', $viewer->id)
                    ->orWhere('user_high_id', $viewer->id);
            })
            ->get(['user_low_id', 'user_high_id'])
            ->map(fn (MatchModel $match): int => $match->user_low_id === $viewer->id
                ? $match->user_high_id
                : $match->user_low_id)
            ->unique()
            ->values();
    }
}
