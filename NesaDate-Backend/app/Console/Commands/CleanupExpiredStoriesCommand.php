<?php

namespace App\Console\Commands;

use App\Models\Story;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Contracts\Filesystem\Filesystem;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Throwable;

#[Signature('stories:cleanup')]
#[Description('Soft delete expired stories and remove their media files')]
class CleanupExpiredStoriesCommand extends Command
{
    private const MEDIA_DIRECTORY = 'stories/';

    public function handle(): int
    {
        // New media lives on the private disk; the public disk is only a
        // legacy fallback for media not yet migrated by media:migrate-private.
        $disks = [Storage::disk('private'), Storage::disk('public')];

        $storiesDeleted = 0;
        $filesDeleted = 0;
        $filesRetained = 0;
        $failures = 0;

        Story::query()
            ->withTrashed()
            ->where('expires_at', '<=', now())
            ->orderBy('id')
            ->chunkById(100, function ($stories) use ($disks, &$storiesDeleted, &$filesDeleted, &$filesRetained, &$failures): void {
                foreach ($stories as $story) {
                    try {
                        $disk = $this->findMediaDisk($story, $disks);

                        if ($disk !== null) {
                            if ($this->isMediaFileStillReferenced($story)) {
                                $filesRetained++;
                            } elseif ($this->deleteMediaFile($story, $disk)) {
                                $filesDeleted++;
                            } else {
                                $failures++;

                                Log::error('Failed to delete story media file.', [
                                    'story_id' => $story->getKey(),
                                    'media_path' => $story->media_path,
                                ]);
                            }
                        }

                        if (! $story->trashed()) {
                            $story->delete();
                            $storiesDeleted++;
                        }
                    } catch (Throwable $exception) {
                        $failures++;

                        Log::error('Failed to clean up an expired story.', [
                            'story_id' => $story->getKey(),
                            'media_path' => $story->media_path,
                            'exception' => $exception->getMessage(),
                        ]);
                    }
                }
            });

        $this->info(sprintf(
            'Story cleanup finished: %d stories deleted, %d media files deleted, %d media files retained (still in use), %d failures.',
            $storiesDeleted,
            $filesDeleted,
            $filesRetained,
            $failures,
        ));

        return $failures === 0 ? self::SUCCESS : self::FAILURE;
    }

    /**
     * Find the first disk (private, then legacy public) holding the story media.
     *
     * @param  array<int, Filesystem>  $disks
     */
    private function findMediaDisk(Story $story, array $disks): ?Filesystem
    {
        if (! $this->isManagedMediaPath($story->media_path)) {
            return null;
        }

        foreach ($disks as $disk) {
            if ($disk->exists($story->media_path)) {
                return $disk;
            }
        }

        return null;
    }

    /**
     * Delete the story media file.
     */
    private function deleteMediaFile(Story $story, Filesystem $disk): bool
    {
        return $disk->delete($story->media_path);
    }

    /**
     * A file may be shared by more than one story row (for example after an
     * import). Only a non-trashed row still needs the file; trashed rows are
     * already deleted and must not keep media alive forever.
     */
    private function isMediaFileStillReferenced(Story $story): bool
    {
        return Story::query()
            ->where('media_path', $story->media_path)
            ->whereKeyNot($story->getKey())
            ->whereNull('deleted_at')
            ->exists();
    }

    /**
     * Only paths inside the managed story directory are ever touched. This
     * prevents a corrupted or crafted database row from deleting other files
     * stored on the public disk.
     */
    private function isManagedMediaPath(?string $path): bool
    {
        if (! is_string($path) || $path === '' || $path !== trim($path)) {
            return false;
        }

        if (str_contains($path, '\\') || str_contains($path, "\0") || str_contains($path, '..')) {
            return false;
        }

        return str_starts_with($path, self::MEDIA_DIRECTORY)
            && strlen($path) > strlen(self::MEDIA_DIRECTORY);
    }
}
