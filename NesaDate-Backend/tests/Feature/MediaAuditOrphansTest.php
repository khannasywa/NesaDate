<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Message;
use App\Models\Story;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MediaAuditOrphansTest extends TestCase
{
    use RefreshDatabase;

    public function test_audit_reports_active_referenced_and_orphans(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();

        // Active referenced in private
        $story = $this->makeStory($owner, 'stories/'.$owner->id.'/active.jpg');
        Storage::disk('private')->put($story->media_path, 'x');

        // Orphan in private
        Storage::disk('private')->put('stories/'.$owner->id.'/orphan.jpg', 'orphan');

        // Legacy referenced in public
        $legacyStory = $this->makeStory($owner, 'stories/'.$owner->id.'/legacy.jpg');
        Storage::disk('public')->put($legacyStory->media_path, 'y');

        $this->artisan('media:audit-orphans')
            ->assertSuccessful()
            ->expectsOutputToContain('active-referenced files: 1')
            ->expectsOutputToContain('active-referenced files (legacy, should migrate): 1')
            ->expectsOutputToContain('unreferenced/orphan files: 1');
    }

    public function test_audit_distinguishes_trashed_only_references(): void
    {
        Storage::fake('private');
        Storage::disk('private')->put('stories/1/trashed-only.jpg', 'x');

        $owner = $this->makeUser();
        $story = Story::create([
            'user_id' => $owner->id,
            'media_path' => 'stories/1/trashed-only.jpg',
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);
        $story->delete(); // soft delete

        $this->artisan('media:audit-orphans')
            ->assertSuccessful()
            ->expectsOutputToContain('trashed-only-referenced files: 1');
    }

    public function test_audit_reports_missing_and_unsafe_references_and_skips_unmanaged_files(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();

        // Referenced in DB, but file is on neither disk.
        $this->makeStory($owner, 'stories/'.$owner->id.'/missing.jpg');

        // Unsafe DB path: rejected from every managed classification.
        $unsafe = $this->makeStory($owner, 'stories/'.$owner->id.'/placeholder.jpg');
        $unsafe->forceFill(['media_path' => '../secret.txt'])->save();

        // Files outside the managed prefixes are excluded from the inventory.
        Storage::disk('private')->put('other/keep.txt', 'keep');
        Storage::disk('private')->put('avatars/'.$owner->id.'/me.jpg', 'avatar');

        $this->artisan('media:audit-orphans')
            ->assertSuccessful()
            ->expectsOutputToContain('5) Missing referenced media (in DB, not found on private/public): 1')
            ->expectsOutputToContain('6) Unsafe/unmanaged DB media_path entries (rejected): 1')
            ->expectsOutputToContain('unreferenced/orphan files: 0')
            ->expectsOutputToContain('7) Filesystem read failures (managed prefixes): 0');

        Storage::disk('private')->assertExists('other/keep.txt');
        Storage::disk('private')->assertExists('avatars/'.$owner->id.'/me.jpg');
    }

    public function test_audit_counts_shared_media_once_and_includes_message_references(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();

        // Shared media: one file referenced by an active and a trashed story.
        $sharedPath = 'stories/'.$owner->id.'/shared.jpg';
        Storage::disk('private')->put($sharedPath, 'shared');
        $storyA = $this->makeStory($owner, $sharedPath);
        $this->makeStory($owner, $sharedPath);
        $storyA->delete();

        $conversation = Conversation::create([
            'type' => 'group',
            'name' => 'Audit group',
            'created_by_id' => $owner->id,
        ]);

        $activeMessage = $this->makeMessage($conversation, $owner, 'chat/messages/active.jpg');
        Storage::disk('private')->put($activeMessage->media_path, 'active');

        $trashedMessage = $this->makeMessage($conversation, $owner, 'chat/messages/trashed.jpg');
        Storage::disk('private')->put($trashedMessage->media_path, 'trashed');
        $trashedMessage->delete();

        $this->artisan('media:audit-orphans')
            ->assertSuccessful()
            ->expectsOutputToContain('1) Active referenced media (non-trashed DB records): 2')
            ->expectsOutputToContain('2) Trashed-only referenced media (only trashed DB records): 1')
            ->expectsOutputToContain('trashed-only-referenced files: 1')
            ->expectsOutputToContain('unreferenced/orphan files: 0');

        // Read-only: every inventoried file is still there afterwards.
        Storage::disk('private')->assertExists($sharedPath);
        Storage::disk('private')->assertExists($activeMessage->media_path);
        Storage::disk('private')->assertExists($trashedMessage->media_path);
    }

    public function test_show_paths_lists_relative_paths_capped_by_limit(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        foreach (['a.jpg', 'b.jpg', 'c.jpg'] as $name) {
            Storage::disk('private')->put('stories/'.$owner->id.'/'.$name, 'orphan');
        }

        $exitCode = Artisan::call('media:audit-orphans', ['--show-paths' => true, '--limit' => 2]);
        $output = Artisan::output();

        $this->assertSame(0, $exitCode);
        $this->assertStringContainsString('stories/'.$owner->id.'/a.jpg', $output);
        $this->assertStringContainsString('... and 1 more', $output);
        $this->assertStringNotContainsString(storage_path('app'), $output);

        // Read-only: inventoried files are untouched.
        foreach (['a.jpg', 'b.jpg', 'c.jpg'] as $name) {
            Storage::disk('private')->assertExists('stories/'.$owner->id.'/'.$name);
        }
    }

    public function test_paths_are_not_shown_without_show_paths_flag(): void
    {
        Storage::fake('private');
        Storage::fake('public');

        $owner = $this->makeUser();
        $orphanPath = 'stories/'.$owner->id.'/hidden-orphan.jpg';
        Storage::disk('private')->put($orphanPath, 'orphan');

        $exitCode = Artisan::call('media:audit-orphans');
        $output = Artisan::output();

        $this->assertSame(0, $exitCode);
        $this->assertStringNotContainsString($orphanPath, $output);

        Storage::disk('private')->assertExists($orphanPath);
    }

    private function makeMessage(Conversation $conversation, User $sender, string $path): Message
    {
        $message = new Message([
            'type' => 'image',
            'body' => null,
            'media_path' => $path,
        ]);
        $message->conversation_id = $conversation->id;
        $message->sender_id = $sender->id;
        $message->save();

        return $message;
    }

    private function makeUser(): User
    {
        $user = User::factory()->create();
        $user->profile()->create(['nickname' => 'User '.$user->id]);

        return $user;
    }

    private function makeStory(User $owner, string $path): Story
    {
        return Story::create([
            'user_id' => $owner->id,
            'media_path' => $path,
            'media_type' => 'image',
            'caption' => null,
            'duration_seconds' => 5,
            'visibility' => 'public',
            'expires_at' => now()->addHours(24),
        ]);
    }
}
