<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('conversation_id');
            $table->foreignId('sender_id')->nullable();
            $table->enum('type', ['text', 'image', 'story_reply', 'system'])->default('text');
            $table->text('body')->nullable();
            $table->string('media_path', 512)->nullable();
            $table->foreignId('story_id')->nullable();
            $table->unsignedBigInteger('reply_to_id')->nullable();
            $table->timestamp('edited_at')->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->timestamp('updated_at')->nullable();
            $table->softDeletes();

            $table->index(['conversation_id', 'id'], 'idx_messages_conversation');
            $table->index(['sender_id', 'created_at'], 'idx_messages_sender');
            $table->index('story_id', 'idx_messages_story');
            $table->index('reply_to_id', 'idx_messages_reply');
            $table->index('deleted_at', 'idx_messages_deleted_at');

            $table->foreign('conversation_id')->references('id')->on('conversations')->cascadeOnDelete();
            $table->foreign('sender_id')->references('id')->on('users')->nullOnDelete();
            $table->foreign('story_id')->references('id')->on('stories')->nullOnDelete();
            $table->foreign('reply_to_id')->references('id')->on('messages')->nullOnDelete();
        });

        if (DB::getDriverName() === 'mysql') {
            // `story_id` is intentionally not part of any CHECK constraint:
            // messages.story_id uses ON DELETE SET NULL, and MySQL 8 rejects
            // CHECK constraints that reference columns used by a SET NULL
            // foreign key (error 3823). The rules that story_id is required
            // for story_reply and must be null for every other type are
            // enforced by the application layer.
            DB::statement(
                'ALTER TABLE `messages` ADD CONSTRAINT `chk_messages_content` CHECK ('
                .'(`type` = \'text\' AND `body` IS NOT NULL AND CHAR_LENGTH(TRIM(`body`)) > 0) '
                .'OR (`type` = \'image\' AND `media_path` IS NOT NULL) '
                .'OR (`type` = \'story_reply\' AND `body` IS NOT NULL AND CHAR_LENGTH(TRIM(`body`)) > 0) '
                .'OR (`type` = \'system\')'
                .')'
            );
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('messages');
    }
};
