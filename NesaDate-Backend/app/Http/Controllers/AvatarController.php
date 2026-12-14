<?php

namespace App\Http\Controllers;

use App\Http\Resources\ProfileResource;
use App\Models\Profile;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class AvatarController extends Controller
{
    /**
     * Upload (or replace) the authenticated user's avatar. The file is
     * stored on the private disk under `avatars/{user_id}/` with a
     * server-generated name; the previous avatar file owned by this user
     * is removed after the new one is stored.
     */
    public function store(Request $request): ProfileResource
    {
        $validated = $request->validate([
            'avatar' => ['required', 'file', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
        ]);

        $user = $request->user();
        $profile = $user->profile()->firstOrCreate([], [
            'nickname' => mb_substr($user->name, 0, 60),
        ]);

        $path = $request->file('avatar')->store('avatars/'.$user->id, 'private');

        $oldPath = $profile->avatar_path;
        $profile->forceFill(['avatar_path' => $path])->save();

        if (is_string($oldPath) && $oldPath !== $path
            && Profile::isSafeAvatarPathForUser($oldPath, (int) $user->id)) {
            Storage::disk('private')->delete($oldPath);
            Storage::disk('public')->delete($oldPath);
        }

        return new ProfileResource(
            $profile->load(['user', 'campus', 'interests']),
        );
    }

    /**
     * Serve the authenticated user's own avatar file. Other users' avatars
     * are intentionally not served here; `avatar_path` values in public
     * payloads remain opaque relative paths.
     */
    public function show(Request $request): BinaryFileResponse
    {
        $user = $request->user();
        $path = $user->profile?->avatar_path;

        abort_if(! is_string($path) || $path === ''
            || ! Profile::isSafeAvatarPathForUser($path, (int) $user->id), 404);

        foreach (['private', 'public'] as $diskName) {
            $disk = Storage::disk($diskName);

            if ($disk->exists($path)) {
                return response()->file($disk->path($path), [
                    'Content-Type' => $disk->mimeType($path) ?: 'application/octet-stream',
                    'Content-Disposition' => 'inline',
                    'X-Content-Type-Options' => 'nosniff',
                ]);
            }
        }

        abort(404);
    }
}
