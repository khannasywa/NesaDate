<?php

namespace App\Http\Controllers;

use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    /**
     * Register a new user together with their profile and settings.
     */
    public function register(RegisterRequest $request): JsonResponse
    {
        $validated = $request->validated();

        $user = DB::transaction(function () use ($validated): User {
            $user = new User([
                'name' => $validated['name'],
                'email' => $validated['email'],
                'password' => $validated['password'],
            ]);

            $user->role = 'user';
            $user->save();

            $user->profile()->create([
                'nickname' => mb_substr($validated['name'], 0, 60),
            ]);

            $user->settings()->create([]);

            return $user;
        });

        $user->load(['profile.campus', 'settings']);

        try {
            $user->sendEmailVerificationNotification();
        } catch (\Throwable $exception) {
            Log::warning('Failed to send email verification notification.', [
                'user_id' => $user->id,
                'exception' => $exception->getMessage(),
            ]);
        }

        return response()->json([
            'message' => 'Registrasi berhasil.',
            'data' => new UserResource($user),
        ], 201);
    }

    /**
     * Authenticate a user and issue a Sanctum token.
     */
    public function login(LoginRequest $request): JsonResponse
    {
        $validated = $request->validated();

        $user = User::where('email', $validated['email'])->first();

        // Uniform failure for unknown email, wrong password, and inactive
        // accounts (F-12): the response must not reveal whether the account
        // exists or why authentication failed. A dummy bcrypt check keeps
        // timing similar when the account does not exist.
        $passwordOk = $user !== null && Hash::check($validated['password'], $user->password);

        if ($user === null) {
            Hash::check($validated['password'], Hash::make('timing-equalization-dummy'));
        }

        if (! $passwordOk || ! $user->is_active) {
            return response()->json([
                'message' => 'Email atau password salah.',
                'errors' => [
                    'email' => ['Email atau password salah.'],
                ],
            ], 422);
        }

        $token = $user->createToken('auth-token')->plainTextToken;

        $user->load(['profile.campus', 'settings']);

        return response()->json([
            'message' => 'Login berhasil.',
            'data' => new UserResource($user),
            'token' => $token,
            'token_type' => 'Bearer',
        ]);
    }

    /**
     * Revoke the token used for the current request.
     */
    public function logout(Request $request): JsonResponse
    {
        $token = $request->user()->currentAccessToken();

        if ($token instanceof PersonalAccessToken) {
            $token->delete();
        }

        return response()->json([
            'message' => 'Logout berhasil.',
        ]);
    }

    /**
     * Revoke every personal access token belonging to the current user.
     * Other users' tokens are never touched.
     */
    public function logoutAll(Request $request): JsonResponse
    {
        $request->user()->tokens()->delete();

        return response()->json([
            'message' => 'Semua sesi berhasil dicabut.',
        ]);
    }

    /**
     * Permanently (soft-)delete the authenticated account after password
     * confirmation and revoke all of its tokens.
     */
    public function destroyAccount(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'password' => ['required', 'string'],
        ]);

        $user = $request->user();

        if (! Hash::check($validated['password'], $user->password)) {
            throw ValidationException::withMessages([
                'password' => ['Password salah.'],
            ]);
        }

        $user->tokens()->delete();
        $user->delete();

        return response()->json([
            'message' => 'Akun berhasil dihapus.',
        ]);
    }

    /**
     * Return the authenticated user with their profile and settings.
     */
    public function user(Request $request): UserResource
    {
        $user = $request->user()->load(['profile.campus', 'settings']);

        return new UserResource($user);
    }
}
