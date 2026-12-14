<?php

namespace App\Http\Controllers;

use App\Http\Resources\PublicProfileResource;
use App\Models\Community;
use App\Models\CommunityMember;
use App\Services\CommunityService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class CommunityMemberController extends Controller
{
    public function __construct(private readonly CommunityService $service) {}

    public function index(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('view', $community);
        $members = CommunityMember::query()
            ->where('community_id', $community->id)
            ->with(['user.profile.campus', 'user.profile.interests', 'user.profile.user.settings'])
            ->get();

        $data = $members->map(fn (CommunityMember $member): array => $this->memberData($member, $request));

        return response()->json(['data' => $data]);
    }

    public function join(Request $request, Community $community): JsonResponse
    {
        $user = $request->user();
        $existing = CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $user->id)
            ->first();
        if ($existing && $existing->status === 'active') {
            return response()->json(['message' => 'Sudah menjadi anggota.'], 200);
        }
        if ($existing && $existing->status === 'banned') {
            return response()->json(['message' => 'Akun dibanned dari komunitas ini.'], 403);
        }
        if ($existing && $existing->status === 'pending') {
            return response()->json(['message' => 'Permintaan sudah dikirim.', 'status' => 'pending'], 200);
        }
        $status = $community->privacy === 'private' ? 'pending' : 'active';
        CommunityMember::query()->updateOrInsert(
            ['community_id' => $community->id, 'user_id' => $user->id],
            [
                'role' => 'member',
                'status' => $status,
                'joined_at' => now(),
                'updated_at' => now(),
                'created_at' => now(),
            ],
        );
        $community->load('conversation');
        if ($status === 'active' && $community->conversation) {
            $this->service->syncMemberToConversation($community->conversation, $user->id, 'member', true);
        }

        return response()->json(['message' => $status === 'pending' ? 'Permintaan bergabung dikirim.' : 'Bergabung.', 'status' => $status]);
    }

    public function leave(Request $request, Community $community): JsonResponse
    {
        $user = $request->user();
        $membership = CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $user->id)
            ->where('status', 'active')
            ->first();
        if (! $membership) {
            return response()->json(['message' => 'Bukan anggota aktif.'], 404);
        }
        if ($membership->role === 'owner') {
            return response()->json(['message' => 'Owner harus transfer kepemilikan sebelum keluar.'], 422);
        }
        $membership->forceFill(['status' => 'left'])->save();
        $community->load('conversation');
        if ($community->conversation) {
            $this->service->syncMemberToConversation($community->conversation, $user->id, 'member', false);
        }

        return response()->json(['message' => 'Keluar dari komunitas.']);
    }

    public function updateRole(Request $request, Community $community, int $userId): JsonResponse
    {
        Gate::authorize('updateMemberRole', $community);
        $data = $request->validate([
            'role' => ['required', 'in:member,moderator,admin,owner'],
        ]);
        $member = CommunityMember::query()
            ->where('community_id', $community->id)
            ->where('user_id', $userId)
            ->where('status', 'active')
            ->firstOrFail();
        // Ownership only changes via transferOwnership; the owner role and
        // one's own role cannot be rewritten through this endpoint.
        abort_if((int) $community->owner_id === $userId && $data['role'] !== 'owner', 403, 'Kepemilikan hanya dapat berubah melalui transfer kepemilikan.');
        abort_if($request->user()->id === $userId && $data['role'] !== 'owner', 403, 'Anda tidak dapat mengubah peran diri sendiri.');
        if ($data['role'] === 'owner') {
            // delegate to transfer logic
            $this->service->transferOwnership($community, $request->user(), $userId);
            $member = CommunityMember::query()
                ->where('community_id', $community->id)
                ->where('user_id', $userId)
                ->with(['user.profile.campus', 'user.profile.interests', 'user.profile.user.settings'])
                ->first();

            return response()->json(['message' => 'Role diperbarui.', 'data' => $member ? $this->memberData($member, $request) : null]);
        }
        $member->forceFill(['role' => $data['role']])->save();
        $community->load('conversation');
        if ($community->conversation) {
            $this->service->syncMemberToConversation($community->conversation, $userId, $data['role'], true);
        }

        $member->load(['user.profile.campus', 'user.profile.interests', 'user.profile.user.settings']);

        return response()->json(['message' => 'Role diperbarui.', 'data' => $this->memberData($member, $request)]);
    }

    public function transferOwner(Request $request, Community $community): JsonResponse
    {
        Gate::authorize('updateMemberRole', $community);
        $data = $request->validate([
            'user_id' => ['required', 'integer', 'exists:users,id'],
        ]);
        $this->service->transferOwnership($community, $request->user(), (int) $data['user_id']);

        return response()->json(['message' => 'Kepemilikan dipindahkan.']);
    }

    public function ban(Request $request, Community $community, int $userId): JsonResponse
    {
        Gate::authorize('manageMembers', $community);
        $this->service->banMember($community, $request->user(), $userId);

        return response()->json(['message' => 'Anggota dibanned.']);
    }

    public function approve(Request $request, Community $community, int $userId): JsonResponse
    {
        Gate::authorize('manageMembers', $community);
        $this->service->approveMember($community, $request->user(), $userId);

        return response()->json(['message' => 'Permintaan bergabung disetujui.']);
    }

    public function reject(Request $request, Community $community, int $userId): JsonResponse
    {
        Gate::authorize('manageMembers', $community);
        $this->service->rejectMember($community, $request->user(), $userId);

        return response()->json(['message' => 'Permintaan bergabung ditolak.']);
    }

    public function unban(Request $request, Community $community, int $userId): JsonResponse
    {
        Gate::authorize('manageMembers', $community);
        $this->service->unbanMember($community, $request->user(), $userId);

        return response()->json(['message' => 'Ban dicabut.']);
    }

    /**
     * Curated member representation; never serializes the User model
     * (which would expose email and internal account fields).
     *
     * @return array<string, mixed>
     */
    private function memberData(CommunityMember $member, Request $request): array
    {
        $profile = $member->user?->profile;

        return [
            'community_id' => $member->community_id,
            'user_id' => $member->user_id,
            'role' => $member->role,
            'status' => $member->status,
            'joined_at' => $member->joined_at,
            'user' => $profile
                ? (new PublicProfileResource($profile))->toArray($request)
                : null,
        ];
    }
}
