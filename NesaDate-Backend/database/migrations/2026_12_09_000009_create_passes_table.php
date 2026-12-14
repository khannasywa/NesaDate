<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('passes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id');
            $table->foreignId('passed_user_id');
            $table->timestamp('created_at')->useCurrent();

            $table->unique(['user_id', 'passed_user_id'], 'uq_passes_pair');
            $table->index('passed_user_id', 'idx_passes_passed_user');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('passed_user_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `passes` ADD CONSTRAINT `chk_passes_not_self` CHECK (`user_id` <> `passed_user_id`)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('passes');
    }
};
