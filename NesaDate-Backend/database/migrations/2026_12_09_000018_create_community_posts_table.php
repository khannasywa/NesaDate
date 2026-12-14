<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('community_posts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('community_id');
            $table->foreignId('author_id')->nullable();
            $table->string('category', 60)->nullable();
            $table->string('title', 180);
            $table->text('body');
            $table->string('media_path', 512)->nullable();
            $table->boolean('is_pinned')->default(false);
            $table->timestamp('published_at')->useCurrent();
            $table->timestamps();
            $table->softDeletes();

            $table->index(['community_id', 'published_at'], 'idx_posts_community_published');
            $table->index(['community_id', 'is_pinned'], 'idx_posts_community_pinned');
            $table->index('author_id', 'idx_posts_author');

            $table->foreign('community_id')->references('id')->on('communities')->cascadeOnDelete();
            $table->foreign('author_id')->references('id')->on('users')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('community_posts');
    }
};
