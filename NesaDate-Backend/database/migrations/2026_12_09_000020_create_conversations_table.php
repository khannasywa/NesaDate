<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('conversations', function (Blueprint $table) {
            $table->id();
            $table->enum('type', ['direct', 'group']);
            $table->string('name', 120)->nullable();
            $table->string('avatar_path', 512)->nullable();
            $table->foreignId('created_by_id')->nullable();
            $table->char('direct_key', 41)->nullable()->unique('uq_conversations_direct_key');
            $table->foreignId('community_id')->nullable()->unique('uq_conversations_community');
            // last_message_id FK is added in 000023 once the messages table exists.
            $table->unsignedBigInteger('last_message_id')->nullable();
            $table->timestamp('last_message_at')->nullable();
            $table->timestamps();

            $table->index('last_message_at', 'idx_conversations_last_message_at');
            $table->index('type', 'idx_conversations_type');

            $table->foreign('created_by_id')->references('id')->on('users')->nullOnDelete();
            $table->foreign('community_id')->references('id')->on('communities')->cascadeOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            DB::statement(
                'ALTER TABLE `conversations` ADD CONSTRAINT `chk_conversations_shape` CHECK ('
                .'(`type` = \'direct\' AND `direct_key` IS NOT NULL AND `name` IS NULL AND `community_id` IS NULL) '
                .'OR (`type` = \'group\' AND `direct_key` IS NULL AND `name` IS NOT NULL)'
                .')'
            );
            DB::statement(
                'ALTER TABLE `conversations` ADD CONSTRAINT `chk_conversations_community` '
                .'CHECK (`community_id` IS NULL OR `type` = \'group\')'
            );
            DB::statement(
                'ALTER TABLE `conversations` ADD CONSTRAINT `chk_conversations_direct_key` '
                .'CHECK (`direct_key` IS NULL OR REGEXP_LIKE(`direct_key`, \'^[1-9][0-9]*:[1-9][0-9]*$\'))'
            );
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('conversations');
    }
};
