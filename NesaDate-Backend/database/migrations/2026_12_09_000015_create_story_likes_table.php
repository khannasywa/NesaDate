<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('story_likes', function (Blueprint $table) {
            $table->foreignId('story_id');
            $table->foreignId('user_id');
            $table->timestamp('created_at')->useCurrent();

            $table->primary(['story_id', 'user_id']);
            $table->index('user_id', 'idx_story_likes_user');

            $table->foreign('story_id')->references('id')->on('stories')->cascadeOnDelete();
            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('story_likes');
    }
};
