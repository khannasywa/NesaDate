<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('profiles', function (Blueprint $table) {
            $table->unsignedBigInteger('user_id');
            $table->primary('user_id');
            $table->string('nickname', 60);
            $table->unsignedTinyInteger('age')->nullable();
            $table->enum('gender', ['male', 'female'])->nullable();
            $table->enum('connection_preference', ['male', 'female', 'everyone'])->default('everyone');
            $table->foreignId('campus_id')->nullable();
            $table->string('faculty', 100)->nullable();
            $table->string('study_program', 100)->nullable();
            $table->unsignedSmallInteger('enrollment_year')->nullable();
            $table->string('avatar_path', 512)->nullable();
            $table->string('bio', 300)->nullable();
            $table->string('city', 100)->nullable();
            $table->string('province', 100)->nullable();
            $table->boolean('is_discoverable')->default(true);
            $table->timestamp('profile_completed_at')->nullable();
            $table->timestamps();

            $table->index(['campus_id', 'gender', 'is_discoverable']);
            $table->index('connection_preference');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
            $table->foreign('campus_id')->references('id')->on('campuses')->nullOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `profiles` ADD CONSTRAINT `chk_profiles_age` CHECK (`age` IS NULL OR `age` BETWEEN 1 AND 120)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('profiles');
    }
};
