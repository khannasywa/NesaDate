<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('story_views', function (Blueprint $table) {
            $table->foreignId('story_id');
            $table->foreignId('viewer_id');
            $table->timestamp('viewed_at')->useCurrent();

            $table->primary(['story_id', 'viewer_id']);
            $table->index('viewer_id', 'idx_story_views_viewer');

            $table->foreign('story_id')->references('id')->on('stories')->cascadeOnDelete();
            $table->foreign('viewer_id')->references('id')->on('users')->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('story_views');
    }
};
