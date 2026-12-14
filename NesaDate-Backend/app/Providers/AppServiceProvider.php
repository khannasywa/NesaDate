<?php

namespace App\Providers;

use App\Models\CommunityPost;
use App\Policies\CommunityPolicy;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // CommunityPost authorization (updatePost/deletePost) lives on
        // CommunityPolicy; without this mapping Gate finds no policy for
        // the post model and always denies.
        Gate::policy(CommunityPost::class, CommunityPolicy::class);

        RateLimiter::for('api', function (Request $request): Limit {
            $key = $request->user()?->id ?: $request->ip();

            return $request->isMethodSafe()
                ? Limit::perMinute(120)->by('read|'.$key)
                : Limit::perMinute(60)->by('write|'.$key);
        });

        RateLimiter::for('login', function (Request $request): array {
            $email = Str::lower((string) $request->input('email'));

            return [
                Limit::perMinute(5)->by('login-account|'.$email.'|'.$request->ip()),
                Limit::perMinute(20)->by('login-ip|'.$request->ip()),
            ];
        });

        RateLimiter::for('register', function (Request $request): array {
            return [
                Limit::perMinute(5)->by('register-minute|'.$request->ip()),
                Limit::perHour(20)->by('register-hour|'.$request->ip()),
            ];
        });
    }
}
