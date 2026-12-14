<?php

namespace App\Http\Controllers;

use App\Http\Resources\CommunityPostResource;
use App\Models\Community;
use App\Models\CommunityPost;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;

class CommunityPostController extends Controller
{
    public function index(Request $request, Community $community): AnonymousResourceCollection
    {
        Gate::authorize('view', $community);
        $posts = CommunityPost::query()
            ->where('community_id', $community->id)
            ->with(['author.profile.campus', 'author.profile.interests', 'author.profile.user.settings'])
            ->orderByDesc('is_pinned')
            ->orderByDesc('published_at')
            ->paginate(20);

        return CommunityPostResource::collection($posts);
    }

    public function store(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('createPost', $community);
        $data = $request->validate([
            'title' => ['required', 'string', 'max:180'],
            'body' => ['required', 'string'],
            'category' => ['nullable', 'string', 'max:60'],
        ]);
        // author_id is not mass-assignable (see CommunityPost::$fillable);
        // set it explicitly from the authenticated user so a client-supplied
        // author_id can never impersonate another member.
        $post = new CommunityPost([
            'community_id' => $community->id,
            'category' => $data['category'] ?? null,
            'title' => $data['title'],
            'body' => $data['body'],
        ]);
        $post->author()->associate($request->user());
        $post->save();

        $post->load(['author.profile.campus', 'author.profile.interests', 'author.profile.user.settings']);

        return response()->json(['message' => 'Post dibuat.', 'data' => new CommunityPostResource($post)], 201);
    }

    public function update(Request $request, CommunityPost $post): JsonResponse
    {
        Gate::authorize('updatePost', $post);
        $data = $request->validate([
            'title' => ['sometimes', 'required', 'string', 'max:180'],
            'body' => ['sometimes', 'required', 'string'],
            'category' => ['nullable', 'string', 'max:60'],
        ]);
        $post->fill($data);
        $post->save();

        return response()->json(['message' => 'Post diperbarui.', 'data' => new CommunityPostResource($post->fresh(['author.profile.campus', 'author.profile.interests', 'author.profile.user.settings']))]);
    }

    public function destroy(Request $request, CommunityPost $post): JsonResponse
    {
        Gate::authorize('deletePost', $post);
        $post->delete();

        return response()->json(['message' => 'Post dihapus.']);
    }
}
