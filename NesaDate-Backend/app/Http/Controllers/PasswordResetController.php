<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password as PasswordRule;
use Throwable;

class PasswordResetController extends Controller
{
    /**
     * Request a password reset link. The response is deliberately uniform
     * whether or not the email is registered (no account enumeration);
     * delivery failures are logged, never surfaced.
     */
    public function forgot(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'string', 'email'],
        ]);

        $user = User::where('email', $validated['email'])->first();

        if ($user !== null) {
            try {
                Password::broker()->sendResetLink(['email' => $validated['email']]);
            } catch (Throwable $exception) {
                Log::warning('Failed to send password reset notification.', [
                    'user_id' => $user->id,
                    'exception' => $exception->getMessage(),
                ]);
            }
        }

        return response()->json([
            'message' => 'Jika email terdaftar, tautan reset password telah dikirim.',
        ], 202);
    }

    /**
     * Reset the password with a broker token and revoke every existing
     * Sanctum token of the account.
     */
    public function reset(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string'],
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'confirmed', PasswordRule::min(8)],
        ]);

        $status = Password::broker()->reset(
            $validated,
            function (User $user, string $password): void {
                $user->forceFill([
                    'password' => $password,
                    'remember_token' => Str::random(60),
                ])->save();

                $user->tokens()->delete();

                event(new PasswordReset($user));
            },
        );

        if ($status === Password::PASSWORD_RESET) {
            return response()->json([
                'message' => 'Password berhasil diubah. Silakan login kembali.',
            ]);
        }

        return response()->json([
            'message' => 'Token reset tidak valid atau kedaluwarsa.',
            'errors' => [
                'token' => ['Token reset tidak valid atau kedaluwarsa.'],
            ],
        ], 422);
    }
}
