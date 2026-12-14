<?php

namespace App\Http\Controllers;

use App\Models\CommunityPost;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class CommunityPostReactionController extends Controller
{
    public function store(Request $request, CommunityPost $post): JsonResponse
    {
        $community = $post->community;
        Gate::authorize('react', $community);
        $data = $request->validate([
            'reaction' => ['required', 'string', 'max:20'],
        ]);
        $user = $request->user();
        $post->reactions()->syncWithoutDetaching([$user->id => ['reaction' => $data['reaction'], 'created_at' => now()]]);

        return response()->json(['message' => 'Reaksi ditambahkan.', 'data' => ['post_id' => $post->id, 'reaction' => $data['reaction']]]);
    }

    public function destroy(Request $request, CommunityPost $post): JsonResponse
    {
        $community = $post->community;
        Gate::authorize('react', $community);
        $user = $request->user();
        $post->reactions()->detach($user->id);

        return response()->json(['message' => 'Reaksi dihapus.']);
    }
}
