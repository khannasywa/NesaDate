<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_interests', function (Blueprint $table) {
            $table->foreignId('user_id');
            $table->foreignId('interest_id');
            $table->timestamp('created_at')->useCurrent();

            $table->primary(['user_id', 'interest_id']);
            $table->index('interest_id', 'idx_user_interests_interest');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('interest_id')->references('id')->on('interests')->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_interests');
    }
};
