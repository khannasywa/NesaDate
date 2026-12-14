<?php

namespace App\Http\Controllers;

use App\Http\Requests\UpdateInterestsRequest;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\ProfileResource;
use App\Models\Profile;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ProfileController extends Controller
{
    /**
     * Return the authenticated user's own profile.
     */
    public function show(Request $request): ProfileResource
    {
        return new ProfileResource(
            $this->profileFor($request->user())->load(['user', 'campus', 'interests']),
        );
    }

    /**
     * Update the authenticated user's own profile.
     */
    public function update(UpdateProfileRequest $request): ProfileResource
    {
        $profile = $this->profileFor($request->user());

        $profile->fill($request->validated())->save();

        return new ProfileResource(
            $profile->load(['user', 'campus', 'interests']),
        );
    }

    /**
     * Replace the authenticated user's interest selection.
     */
    public function updateInterests(UpdateInterestsRequest $request): ProfileResource
    {
        $user = $request->user();
        $profile = $this->profileFor($user);

        $interestIds = $request->validated()['interests'];

        DB::transaction(function () use ($user, $interestIds): void {
            $user->interests()->sync($interestIds);
        });

        return new ProfileResource(
            $profile->load(['user', 'campus', 'interests']),
        );
    }

    /**
     * Mark the authenticated user's onboarding as completed.
     */
    public function complete(Request $request): ProfileResource
    {
        $user = $request->user();
        $profile = $this->profileFor($user);

        $this->ensureOnboardingIsComplete($user, $profile);

        if ($profile->profile_completed_at === null) {
            $profile->profile_completed_at = now();
            $profile->save();
        }

        return new ProfileResource(
            $profile->load(['user', 'campus', 'interests']),
        );
    }

    /**
     * Every user owns exactly one profile; create a minimal one when missing.
     */
    private function profileFor(User $user): Profile
    {
        return $user->profile()->firstOrCreate([], [
            'nickname' => mb_substr($user->name, 0, 60),
        ]);
    }

    /**
     * Ensure every required onboarding field has been filled in.
     */
    private function ensureOnboardingIsComplete(User $user, Profile $profile): void
    {
        $required = [
            'nickname' => $profile->nickname,
            'age' => $profile->age,
            'gender' => $profile->gender,
            'campus_id' => $profile->campus_id,
            'faculty' => $profile->faculty,
            'study_program' => $profile->study_program,
            'enrollment_year' => $profile->enrollment_year,
        ];

        $errors = [];

        foreach ($required as $field => $value) {
            if ($value === null || $value === '') {
                $errors[$field] = ['Lengkapi '.str_replace('_', ' ', $field).' sebelum menyelesaikan onboarding.'];
            }
        }

        if ($user->interests()->count() < 2) {
            $errors['interests'] = ['Pilih minimal 2 interests sebelum menyelesaikan onboarding.'];
        }

        if ($errors !== []) {
            throw ValidationException::withMessages($errors);
        }
    }
}
