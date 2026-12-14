<?php

namespace App\Http\Controllers;

use App\Models\UserSetting;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SettingsController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        $user = $request->user();
        $settings = UserSetting::query()->firstOrCreate(['user_id' => $user->id]);

        return response()->json(['data' => $settings]);
    }

    public function update(Request $request): JsonResponse
    {
        $user = $request->user();
        $settings = UserSetting::query()->firstOrCreate(['user_id' => $user->id]);

        $data = $request->validate([
            'profile_visibility' => ['sometimes', 'in:public,campus,matches,private'],
            'show_age' => ['sometimes', 'boolean'],
            'show_campus' => ['sometimes', 'boolean'],
            'show_online_status' => ['sometimes', 'boolean'],
            'allow_messages' => ['sometimes', 'in:everyone,matches,nobody'],
            'allow_story_replies' => ['sometimes', 'boolean'],
            'notify_likes' => ['sometimes', 'boolean'],
            'notify_matches' => ['sometimes', 'boolean'],
            'notify_messages' => ['sometimes', 'boolean'],
            'notify_community' => ['sometimes', 'boolean'],
            'daily_limit_minutes' => ['nullable', 'integer', 'min:0'],
            'quiet_hours_start' => ['nullable', 'date_format:H:i'],
            'quiet_hours_end' => ['nullable', 'date_format:H:i'],
        ]);

        $settings->fill($data);
        $settings->save();

        return response()->json(['message' => 'Pengaturan diperbarui.', 'data' => $settings]);
    }
}
