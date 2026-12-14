<?php

namespace App\Http\Controllers;

use App\Http\Resources\NotificationResource;
use App\Models\Notification;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class NotificationController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $user = $request->user();
        $list = Notification::query()
            ->where('user_id', $user->id)
            ->with(['actor.profile.campus', 'actor.profile.interests', 'actor.profile.user.settings'])
            ->orderByDesc('created_at')
            ->paginate(20);

        return NotificationResource::collection($list);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        $user = $request->user();
        $count = Notification::query()
            ->where('user_id', $user->id)
            ->whereNull('read_at')
            ->count();

        return response()->json(['unread_count' => $count]);
    }

    public function markRead(Request $request, Notification $notification): JsonResponse
    {
        $user = $request->user();
        if ((int) $notification->user_id !== (int) $user->id) {
            abort(403, 'Forbidden.');
        }
        if ($notification->read_at === null) {
            $notification->forceFill(['read_at' => now()])->save();
        }

        $notification->load(['actor.profile.campus', 'actor.profile.interests', 'actor.profile.user.settings']);

        return response()->json(['message' => 'Dibaca.', 'data' => new NotificationResource($notification)]);
    }

    public function readAll(Request $request): JsonResponse
    {
        $user = $request->user();
        Notification::query()
            ->where('user_id', $user->id)
            ->whereNull('read_at')
            ->update(['read_at' => now()]);

        return response()->json(['message' => 'Semua dibaca.']);
    }

    public function destroy(Request $request, Notification $notification): JsonResponse
    {
        $user = $request->user();
        if ((int) $notification->user_id !== (int) $user->id) {
            abort(403, 'Forbidden.');
        }
        $notification->delete();

        return response()->json(['message' => 'Dihapus.']);
    }
}
