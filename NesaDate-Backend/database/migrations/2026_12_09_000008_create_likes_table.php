<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('likes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('sender_id');
            $table->foreignId('receiver_id');
            $table->timestamp('created_at')->useCurrent();
            $table->timestamp('withdrawn_at')->nullable();

            $table->unique(['sender_id', 'receiver_id'], 'uq_likes_pair');
            $table->index(['receiver_id', 'withdrawn_at', 'created_at'], 'idx_likes_receiver_active');

            $table->foreign('sender_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('receiver_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `likes` ADD CONSTRAINT `chk_likes_not_self` CHECK (`sender_id` <> `receiver_id`)');
            DB::statement('ALTER TABLE `likes` ADD CONSTRAINT `chk_likes_withdrawn` CHECK (`withdrawn_at` IS NULL OR `withdrawn_at` >= `created_at`)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('likes');
    }
};
