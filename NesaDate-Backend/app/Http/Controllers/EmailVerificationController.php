<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Throwable;

class EmailVerificationController extends Controller
{
    /**
     * Send (or resend) the verification link for the authenticated user.
     * The response is deliberately uniform whether or not the account is
     * already verified, so it cannot be used for account enumeration.
     */
    public function send(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user !== null && ! $user->hasVerifiedEmail()) {
            $this->sendVerification($user);
        }

        return response()->json([
            'message' => 'Jika akun ini memerlukan verifikasi, tautan verifikasi telah dikirim.',
        ], 202);
    }

    /**
     * Verify an email address from a signed link.
     * The `signed` middleware (see routes/api.php) validates the signature
     * and expiry; the email hash binds the link to this exact address.
     * Verifying an already-verified address is an idempotent success.
     */
    public function verify(Request $request, int $id, string $hash): JsonResponse
    {
        $user = User::query()->find($id);

        abort_if($user === null, 404);
        abort_if(! hash_equals(sha1($user->getEmailForVerification()), $hash), 403);

        if (! $user->hasVerifiedEmail()) {
            $user->markEmailAsVerified();
        }

        return response()->json([
            'message' => 'Email berhasil diverifikasi.',
        ]);
    }

    private function sendVerification(User $user): void
    {
        try {
            $user->sendEmailVerificationNotification();
        } catch (Throwable $exception) {
            Log::warning('Failed to send email verification notification.', [
                'user_id' => $user->id,
                'exception' => $exception->getMessage(),
            ]);
        }
    }
}
