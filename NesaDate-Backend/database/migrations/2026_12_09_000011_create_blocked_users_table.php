<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('blocked_users', function (Blueprint $table) {
            $table->id();
            $table->foreignId('blocker_id');
            $table->foreignId('blocked_id');
            $table->string('reason', 255)->nullable();
            $table->timestamp('created_at')->useCurrent();

            $table->unique(['blocker_id', 'blocked_id'], 'uq_blocked_pair');
            $table->index('blocked_id', 'idx_blocked_blocked_user');

            $table->foreign('blocker_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('blocked_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `blocked_users` ADD CONSTRAINT `chk_blocked_not_self` CHECK (`blocker_id` <> `blocked_id`)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('blocked_users');
    }
};
