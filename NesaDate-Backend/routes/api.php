<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\AvatarController;
use App\Http\Controllers\BlockedUserController;
use App\Http\Controllers\CommunityController;
use App\Http\Controllers\CommunityMemberController;
use App\Http\Controllers\CommunityPostController;
use App\Http\Controllers\CommunityPostReactionController;
use App\Http\Controllers\ConversationController;
use App\Http\Controllers\ConversationMemberController;
use App\Http\Controllers\DiscoverController;
use App\Http\Controllers\EmailVerificationController;
use App\Http\Controllers\FavoriteController;
use App\Http\Controllers\LikeController;
use App\Http\Controllers\MatchController;
use App\Http\Controllers\MediaController;
use App\Http\Controllers\MessageController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\PassController;
use App\Http\Controllers\PasswordResetController;
use App\Http\Controllers\ProfileController;
use App\Http\Controllers\ReferenceDataController;
use App\Http\Controllers\SettingsController;
use App\Http\Controllers\StoryController;
use Illuminate\Support\Facades\Route;

Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:register');
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:login');

Route::post('/forgot-password', [PasswordResetController::class, 'forgot'])->middleware('throttle:6,1');
Route::post('/reset-password', [PasswordResetController::class, 'reset'])->middleware('throttle:6,1');

Route::get('/email/verify/{id}/{hash}', [EmailVerificationController::class, 'verify'])
    ->middleware(['signed', 'throttle:10,1'])
    ->name('verification.verify');

Route::middleware(['auth:sanctum', 'throttle:api'])->group(function (): void {
    Route::get('/user', [AuthController::class, 'user']);
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::post('/logout-all', [AuthController::class, 'logoutAll']);
    Route::delete('/user', [AuthController::class, 'destroyAccount']);
    Route::post('/email/verification-notification', [EmailVerificationController::class, 'send'])
        ->name('verification.send');

    Route::get('/settings', [SettingsController::class, 'show']);
    Route::patch('/settings', [SettingsController::class, 'update']);

    Route::get('/profile', [ProfileController::class, 'show']);
    Route::match(['put', 'patch'], '/profile', [ProfileController::class, 'update']);
    Route::put('/profile/interests', [ProfileController::class, 'updateInterests']);
    Route::post('/onboarding/complete', [ProfileController::class, 'complete']);
    Route::post('/profile/avatar', [AvatarController::class, 'store']);
    Route::get('/profile/avatar/media', [AvatarController::class, 'show'])->name('avatar.media');

    Route::get('/campuses', [ReferenceDataController::class, 'campuses']);
    Route::get('/interests', [ReferenceDataController::class, 'interests']);

    Route::get('/discover', [DiscoverController::class, 'index']);

    Route::post('/likes', [LikeController::class, 'store']);
    Route::get('/likes/sent', [LikeController::class, 'sent']);
    Route::get('/likes/received', [LikeController::class, 'received']);

    Route::post('/passes', [PassController::class, 'store']);

    Route::get('/matches', [MatchController::class, 'index']);
    Route::delete('/matches/{match}', [MatchController::class, 'destroy']);

    Route::get('/favorites', [FavoriteController::class, 'index']);
    Route::post('/favorites', [FavoriteController::class, 'store']);
    Route::delete('/favorites/{user}', [FavoriteController::class, 'destroy']);

    Route::get('/blocked-users', [BlockedUserController::class, 'index']);
    Route::post('/blocked-users', [BlockedUserController::class, 'store']);
    Route::delete('/blocked-users/{user}', [BlockedUserController::class, 'destroy']);

    Route::get('/conversations', [ConversationController::class, 'index']);
    Route::post('/conversations/direct', [ConversationController::class, 'storeDirect']);
    Route::post('/conversations/group', [ConversationController::class, 'storeGroup']);
    Route::get('/conversations/{conversation}', [ConversationController::class, 'show']);
    Route::get('/conversations/{conversation}/messages', [MessageController::class, 'index']);
    Route::post('/conversations/{conversation}/messages', [MessageController::class, 'store']);
    Route::post('/conversations/{conversation}/read', [ConversationController::class, 'markRead']);
    Route::post('/conversations/{conversation}/members', [ConversationMemberController::class, 'store']);
    Route::patch('/conversations/{conversation}/members/{userId}', [ConversationMemberController::class, 'update']);
    Route::delete('/conversations/{conversation}/members/{userId}', [ConversationMemberController::class, 'destroy']);
    Route::delete('/messages/{message}', [MessageController::class, 'destroy']);

    Route::get('/stories/feed', [StoryController::class, 'feed']);
    Route::post('/stories', [StoryController::class, 'store']);
    Route::get('/stories/{story}', [StoryController::class, 'show']);
    Route::post('/stories/{story}/views', [StoryController::class, 'view']);
    Route::get('/stories/{story}/views', [StoryController::class, 'viewers']);
    Route::post('/stories/{story}/likes', [StoryController::class, 'like']);
    Route::delete('/stories/{story}/likes', [StoryController::class, 'unlike']);
    Route::delete('/stories/{story}', [StoryController::class, 'destroy']);

    Route::get('/stories/{story}/media', [MediaController::class, 'story'])->name('media.story');
    Route::get('/messages/{message}/media', [MediaController::class, 'message'])->name('media.message');

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount']);
    Route::post('/notifications/read-all', [NotificationController::class, 'readAll']);
    Route::post('/notifications/{notification}/read', [NotificationController::class, 'markRead']);
    Route::delete('/notifications/{notification}', [NotificationController::class, 'destroy']);

    Route::get('/communities', [CommunityController::class, 'index']);
    Route::post('/communities', [CommunityController::class, 'store']);
    Route::get('/communities/{community}', [CommunityController::class, 'show']);
    Route::patch('/communities/{community}', [CommunityController::class, 'update']);
    Route::delete('/communities/{community}', [CommunityController::class, 'destroy']);
    Route::get('/communities/{community}/members', [CommunityMemberController::class, 'index']);
    Route::post('/communities/{community}/join', [CommunityMemberController::class, 'join']);
    Route::delete('/communities/{community}/leave', [CommunityMemberController::class, 'leave']);
    Route::post('/communities/{community}/transfer-owner', [CommunityMemberController::class, 'transferOwner']);
    Route::patch('/communities/{community}/members/{userId}', [CommunityMemberController::class, 'updateRole']);
    Route::post('/communities/{community}/members/{userId}/approve', [CommunityMemberController::class, 'approve']);
    Route::post('/communities/{community}/members/{userId}/reject', [CommunityMemberController::class, 'reject']);
    Route::post('/communities/{community}/members/{userId}/ban', [CommunityMemberController::class, 'ban']);
    Route::post('/communities/{community}/members/{userId}/unban', [CommunityMemberController::class, 'unban']);
    Route::get('/communities/{community}/posts', [CommunityPostController::class, 'index']);
    Route::post('/communities/{community}/posts', [CommunityPostController::class, 'store']);
    Route::patch('/community-posts/{post}', [CommunityPostController::class, 'update']);
    Route::delete('/community-posts/{post}', [CommunityPostController::class, 'destroy']);
    Route::post('/community-posts/{post}/reactions', [CommunityPostReactionController::class, 'store']);
    Route::delete('/community-posts/{post}/reactions', [CommunityPostReactionController::class, 'destroy']);
});
