<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SendMessageRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * `system` messages can only be produced by the application itself, so
     * clients may send text, image and story_reply messages.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'type' => ['required', 'string', 'in:text,image,story_reply'],
            'body' => [
                'nullable',
                'string',
                'max:5000',
                'required_if:type,text,story_reply',
            ],
            'image' => [
                'nullable',
                'file',
                'required_if:type,image',
                'mimes:jpg,jpeg,png,webp,gif',
                'max:10240',
            ],
            'story_id' => [
                'nullable',
                'integer',
                'required_if:type,story_reply',
                'exists:stories,id',
            ],
            'reply_to_id' => ['nullable', 'integer', 'exists:messages,id'],
        ];
    }
}
