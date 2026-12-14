<?php

namespace App\Http\Requests;

use App\Models\Profile;
use Closure;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateProfileRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Normalise the Flutter-facing labels into the values stored by the database.
     */
    protected function prepareForValidation(): void
    {
        if ($this->has('gender')) {
            $this->merge(['gender' => $this->normalizeGender($this->input('gender'))]);
        }

        if ($this->has('connection_preference')) {
            $this->merge([
                'connection_preference' => $this->normalizeConnectionPreference($this->input('connection_preference')),
            ]);
        }
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'nickname' => ['sometimes', 'required', 'string', 'max:60'],
            'age' => ['sometimes', 'nullable', 'integer', 'between:1,120'],
            'gender' => ['sometimes', 'nullable', 'in:male,female'],
            'connection_preference' => ['sometimes', 'required', 'in:male,female,everyone'],
            'campus_id' => [
                'sometimes',
                'nullable',
                'integer',
                Rule::exists('campuses', 'id')->where('is_active', true),
            ],
            'faculty' => ['sometimes', 'nullable', 'string', 'max:100'],
            'study_program' => ['sometimes', 'nullable', 'string', 'max:100'],
            'enrollment_year' => ['sometimes', 'nullable', 'integer', 'between:1900,2100'],
            'avatar_path' => [
                'sometimes',
                'nullable',
                'string',
                'max:512',
                function (string $attribute, mixed $value, Closure $fail): void {
                    if ($value !== null && ! Profile::isSafeAvatarPathForUser($value, (int) $this->user()->id)) {
                        $fail('Format avatar_path tidak valid.');
                    }
                },
            ],
            'bio' => ['sometimes', 'nullable', 'string', 'max:300'],
            'city' => ['sometimes', 'nullable', 'string', 'max:100'],
            'province' => ['sometimes', 'nullable', 'string', 'max:100'],
            'is_discoverable' => ['sometimes', 'boolean'],
        ];
    }

    private function normalizeGender(mixed $value): mixed
    {
        if (! is_string($value)) {
            return $value;
        }

        return match (strtolower(trim($value))) {
            'boy', 'male', 'laki-laki', 'laki laki' => 'male',
            'girl', 'female', 'perempuan' => 'female',
            default => $value,
        };
    }

    private function normalizeConnectionPreference(mixed $value): mixed
    {
        if (! is_string($value)) {
            return $value;
        }

        return match (strtolower(trim($value))) {
            'boy', 'male' => 'male',
            'girl', 'female' => 'female',
            'both', 'everyone', 'semua' => 'everyone',
            default => $value,
        };
    }
}
