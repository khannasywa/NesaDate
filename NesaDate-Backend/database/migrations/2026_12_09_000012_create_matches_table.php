<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('matches', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_low_id');
            $table->foreignId('user_high_id');
            $table->enum('status', ['active', 'unmatched'])->default('active');
            $table->timestamp('matched_at')->useCurrent();
            $table->timestamp('unmatched_at')->nullable();
            $table->foreignId('unmatched_by')->nullable();
            $table->timestamps();

            $table->unique(['user_low_id', 'user_high_id'], 'uq_matches_pair');
            $table->index(['user_low_id', 'status'], 'idx_matches_low_status');
            $table->index(['user_high_id', 'status'], 'idx_matches_high_status');

            $table->foreign('user_low_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('user_high_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('unmatched_by')->references('id')->on('users')->nullOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `matches` ADD CONSTRAINT `chk_matches_order` CHECK (`user_low_id` < `user_high_id`)');
            DB::statement(
                'ALTER TABLE `matches` ADD CONSTRAINT `chk_matches_status` CHECK ('
                .'(`status` = \'active\' AND `unmatched_at` IS NULL) '
                .'OR (`status` = \'unmatched\' AND `unmatched_at` IS NOT NULL)'
                .')'
            );
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('matches');
    }
};
