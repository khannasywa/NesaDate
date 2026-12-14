<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('user_photos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id');
            $table->string('path', 512);
            $table->unsignedTinyInteger('sort_order')->default(0);
            $table->unsignedSmallInteger('width')->nullable();
            $table->unsignedSmallInteger('height')->nullable();
            $table->string('mime_type', 50)->nullable();
            $table->timestamp('created_at')->useCurrent();

            $table->unique(['user_id', 'sort_order'], 'uq_user_photos_order');

            $table->foreign('user_id')->references('id')->on('users')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement('ALTER TABLE `user_photos` ADD CONSTRAINT `chk_user_photos_sort` CHECK (`sort_order` >= 0)');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('user_photos');
    }
};
