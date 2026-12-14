<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('stories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id');
            $table->string('media_path', 512);
            $table->enum('media_type', ['image', 'video'])->default('image');
            $table->string('caption', 255)->nullable();
            $table->unsignedSmallInteger('duration_seconds')->default(5);
            $table->enum('visibility', ['public', 'matches', 'private'])->default('public');
            $table->timestamp('expires_at');
            $table->timestamps();
            $table->softDeletes();

            $table->index(['user_id', 'expires_at'], 'idx_stories_user_expiry');
            $table->index('expires_at', 'idx_stories_expiry');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `stories` ADD CONSTRAINT `chk_stories_duration` CHECK (`duration_seconds` > 0)');
            DB::statement('ALTER TABLE `stories` ADD CONSTRAINT `chk_stories_expiry` CHECK (`created_at` IS NULL OR `expires_at` > `created_at`)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('stories');
    }
};
