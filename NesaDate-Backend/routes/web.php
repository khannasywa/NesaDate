<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

// Landing page for the default Laravel password-reset notification,
// which builds its action URL via route('password.reset', ...).
// Without this named route the notification cannot be sent at all.
// There is no web reset form: the page hands the token to the mobile
// app, whose login screen has a token-based reset flow
// (POST /api/reset-password). A deep link can replace this page later.
Route::get('/password-reset/{token}', function (string $token, Request $request) {
    $email = (string) $request->query('email', '');

    return response()->view('password-reset', [
        'token' => $token,
        'email' => $email,
    ]);
})->name('password.reset');
