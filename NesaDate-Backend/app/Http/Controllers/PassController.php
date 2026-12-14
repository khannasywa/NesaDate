<?php

namespace App\Http\Controllers;

use App\Http\Requests\TargetUserRequest;
use App\Models\User;
use App\Services\MatchingService;
use Illuminate\Http\JsonResponse;

class PassController extends Controller
{
    public function __construct(private readonly MatchingService $matching) {}

    /**
     * Pass on another user so they no longer appear in discover.
     */
    public function store(TargetUserRequest $request): JsonResponse
    {
        $user = $request->user();
        $target = User::findOrFail($request->validated('user_id'));

        abort_if(
            $this->matching->isBlockedBetween($user, $target),
            403,
            'Interaksi tidak diizinkan.',
        );

        $result = $this->matching->pass($user, $target);

        return response()->json([
            'message' => $result['created'] ? 'Pass berhasil.' : 'Pengguna sudah di-pass.',
            'data' => [
                'id' => $result['pass']->id,
                'user_id' => $target->id,
                'created_at' => $result['pass']->created_at?->toIso8601String(),
            ],
        ], $result['created'] ? 201 : 200);
    }
}
