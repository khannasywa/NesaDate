<?php

namespace App\Http\Controllers;

use App\Http\Resources\CommunityResource;
use App\Models\Community;
use App\Services\CommunityService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;

class CommunityController extends Controller
{
    public function __construct(private readonly CommunityService $service) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();
        $q = Community::query()->with(['owner.profile.campus', 'owner.profile.interests', 'owner.profile.user.settings', 'conversation']);
        $q->where(function ($qq) use ($user) {
            $qq->where('privacy', 'public')
                ->orWhereHas('members', function ($m) use ($user) {
                    $m->where('users.id', $user->id)->where('community_members.status', 'active');
                });
        });
        $list = $q->orderByDesc('id')->paginate(20);

        return CommunityResource::collection($list);
    }

    public function show(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('view', $community);
        $community->load(['owner.profile.campus', 'owner.profile.interests', 'owner.profile.user.settings', 'conversation']);

        return response()->json(['data' => new CommunityResource($community)]);
    }

    public function store(Request $request): JsonResponse
    {
        Gate::authorize('create', Community::class);
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'slug' => ['nullable', 'string', 'max:140'],
            'username' => ['required', 'string', 'max:60'],
            'category' => ['required', 'string', 'max:60'],
            'description' => ['nullable', 'string'],
            'privacy' => ['nullable', 'in:public,private'],
        ]);
        $community = $this->service->createCommunity($request->user(), $data);

        $community->load(['owner.profile.campus', 'owner.profile.interests', 'owner.profile.user.settings', 'conversation']);

        return response()->json(['message' => 'Komunitas dibuat.', 'data' => new CommunityResource($community)], 201);
    }

    public function update(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('update', $community);
        $data = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:120'],
            'description' => ['nullable', 'string'],
            'privacy' => ['sometimes', 'in:public,private'],
        ]);
        $community->fill($data);
        $community->save();

        return response()->json(['message' => 'Komunitas diperbarui.', 'data' => new CommunityResource($community->fresh(['owner.profile.campus', 'owner.profile.interests', 'owner.profile.user.settings', 'conversation']))]);
    }

    public function destroy(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('delete', $community);
        $community->delete();

        return response()->json(['message' => 'Komunitas dihapus.']);
    }
}
