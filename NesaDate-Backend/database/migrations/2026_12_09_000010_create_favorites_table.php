<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('favorites', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id');
            $table->foreignId('favorite_user_id');
            $table->timestamp('created_at')->useCurrent();

            $table->unique(['user_id', 'favorite_user_id'], 'uq_favorites_pair');
            $table->index('favorite_user_id', 'idx_favorites_favorite_user');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('favorite_user_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `favorites` ADD CONSTRAINT `chk_favorites_not_self` CHECK (`user_id` <> `favorite_user_id`)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('favorites');
    }
};
