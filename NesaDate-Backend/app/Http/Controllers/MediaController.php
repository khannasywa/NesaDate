<?php

namespace App\Http\Controllers;

use App\Models\Message;
use App\Models\Story;
use Illuminate\Contracts\Filesystem\Filesystem;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class MediaController extends Controller
{
    /**
     * Serve a story media file to viewers allowed by story visibility.
     */
    public function story(Request $request, Story $story): BinaryFileResponse
    {
        Gate::authorize('view', $story);

        return $this->fileResponse($story->media_path);
    }

    /**
     * Serve a chat attachment only to active conversation members.
     */
    public function message(Request $request, Message $message): BinaryFileResponse
    {
        $conversation = $message->conversation;

        abort_if($conversation === null, 404);

        Gate::authorize('view', $conversation);

        return $this->fileResponse($message->media_path);
    }

    /**
     * Resolve a stored media path on the private disk (with a legacy
     * public-disk fallback for media not yet migrated) and stream it.
     * Paths come from the database, never directly from the request, but
     * corrupted/traversal paths are still rejected defensively.
     */
    private function fileResponse(?string $path): BinaryFileResponse
    {
        abort_if(! $this->isSafeRelativePath($path), 404);

        $disk = $this->diskContaining($path);

        abort_if($disk === null, 404);

        return response()->file($disk->path($path), [
            'Content-Type' => $disk->mimeType($path) ?: 'application/octet-stream',
            'Content-Disposition' => 'inline',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    private function diskContaining(string $path): ?Filesystem
    {
        foreach (['private', 'public'] as $name) {
            $disk = Storage::disk($name);

            if ($disk->exists($path)) {
                return $disk;
            }
        }

        return null;
    }

    private function isSafeRelativePath(?string $path): bool
    {
        if (! is_string($path) || $path === '' || $path !== trim($path)) {
            return false;
        }

        return ! str_contains($path, '\\')
            && ! str_contains($path, "\0")
            && ! str_contains($path, '..')
            && ! str_starts_with($path, '/');
    }
}
