<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('community_post_reactions', function (Blueprint $table) {
            $table->foreignId('post_id');
            $table->foreignId('user_id');
            $table->string('reaction', 20);
            $table->timestamp('created_at')->useCurrent();

            $table->primary(['post_id', 'user_id']);
            $table->index('user_id', 'idx_post_reactions_user');

            $table->foreign('post_id')->references('id')->on('community_posts')->cascadeOnDelete();
            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('community_post_reactions');
    }
};
