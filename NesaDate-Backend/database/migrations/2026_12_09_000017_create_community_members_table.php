<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('community_members', function (Blueprint $table) {
            $table->foreignId('community_id');
            $table->foreignId('user_id');
            $table->enum('role', ['member', 'moderator', 'admin', 'owner'])->default('member');
            $table->enum('status', ['pending', 'active', 'left', 'banned'])->default('active');
            $table->timestamp('joined_at')->useCurrent();
            $table->timestamps();

            $table->primary(['community_id', 'user_id']);
            $table->unique(['user_id', 'community_id'], 'uq_community_members_reverse');
            $table->index(['user_id', 'status'], 'idx_community_members_user_status');

            $table->foreign('community_id')->references('id')->on('communities')->cascadeOnDelete();
            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement(
                'ALTER TABLE `community_members` ADD CONSTRAINT `chk_community_members_owner_active` '
                .'CHECK (`role` <> \'owner\' OR `status` = \'active\')'
            );
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('community_members');
    }
};
