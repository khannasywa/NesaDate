<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_settings', function (Blueprint $table) {
            $table->unsignedBigInteger('user_id');
            $table->primary('user_id');
            $table->enum('profile_visibility', ['public', 'campus', 'matches', 'private'])->default('campus');
            $table->boolean('show_age')->default(true);
            $table->boolean('show_campus')->default(true);
            $table->boolean('show_online_status')->default(true);
            $table->enum('allow_messages', ['everyone', 'matches', 'nobody'])->default('matches');
            $table->boolean('allow_story_replies')->default(true);
            $table->boolean('notify_likes')->default(true);
            $table->boolean('notify_matches')->default(true);
            $table->boolean('notify_messages')->default(true);
            $table->boolean('notify_community')->default(true);
            $table->unsignedSmallInteger('daily_limit_minutes')->nullable();
            $table->time('quiet_hours_start')->nullable();
            $table->time('quiet_hours_end')->nullable();
            $table->timestamps();

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_settings');
    }
};
