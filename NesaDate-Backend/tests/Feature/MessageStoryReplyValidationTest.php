<?php

namespace Tests\Feature;

use App\Models\Message;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class MessageStoryReplyValidationTest extends TestCase
{
    public function test_story_id_is_required_for_story_reply_messages(): void
    {
        $message = new Message([
            'conversation_id' => 1,
            'type' => 'story_reply',
            'body' => 'Nice story!',
        ]);

        $this->assertValidationFails(
            $message,
            'The story_id field is required when type is story_reply.',
        );
    }

    public function test_story_id_must_be_null_for_non_story_reply_messages(): void
    {
        $message = new Message([
            'conversation_id' => 1,
            'type' => 'text',
            'body' => 'Hello there.',
            'story_id' => 42,
        ]);

        $this->assertValidationFails(
            $message,
            'The story_id field must be null when type is not story_reply.',
        );
    }

    private function assertValidationFails(Message $message, string $expectedMessage): void
    {
        try {
            $message->save();
        } catch (ValidationException $exception) {
            $this->assertSame([$expectedMessage], $exception->errors()['story_id'] ?? []);
            $this->assertFalse($message->exists);

            return;
        }

        $this->fail('Expected a ValidationException to be thrown.');
    }
}
