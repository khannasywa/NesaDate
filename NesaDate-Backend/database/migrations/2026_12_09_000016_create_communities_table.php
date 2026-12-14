<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('communities', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120);
            $table->string('slug', 140)->unique();
            $table->string('username', 60)->unique();
            $table->string('category', 60);
            $table->text('description')->nullable();
            $table->string('logo_path', 512)->nullable();
            $table->string('cover_path', 512)->nullable();
            $table->enum('privacy', ['public', 'private'])->default('public');
            $table->foreignId('owner_id');
            $table->boolean('is_verified')->default(false);
            $table->timestamps();
            $table->softDeletes();

            $table->index(['category', 'is_verified'], 'idx_communities_category');
            $table->index('owner_id', 'idx_communities_owner');
            $table->index('deleted_at', 'idx_communities_deleted');

            $table->foreign('owner_id')->references('id')->on('users')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('communities');
    }
};
