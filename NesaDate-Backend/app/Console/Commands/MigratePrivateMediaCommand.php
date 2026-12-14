<?php

namespace App\Console\Commands;

use App\Models\Message;
use App\Models\Story;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Contracts\Filesystem\Filesystem;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Throwable;

#[Signature('media:migrate-private {--dry-run : List planned actions without copying or deleting files}')]
#[Description('Copy legacy public-disk story/chat media to the private disk and remove the public copies')]
class MigratePrivateMediaCommand extends Command
{
    /**
     * Only database-referenced media under managed directories is migrated.
     * Unreferenced public files are never touched.
     *
     * Per-path outcomes:
     * - source only: copy to private, verify by checksum, then delete source.
     * - both, identical checksum: private copy verified; delete source.
     * - both, different checksum (any size): CONFLICT — never overwrite,
     *   never delete source.
     * - destination only: already present in private, nothing to do.
     * - neither: missing.
     * - copy/verification failure: source is always retained.
     */
    public function handle(): int
    {
        $source = Storage::disk('public');
        $destination = Storage::disk('private');
        $dryRun = (bool) $this->option('dry-run');

        $rawPaths = Story::query()->withTrashed()->pluck('media_path')
            ->merge(Message::query()->withTrashed()->pluck('media_path'))
            ->filter(fn ($path): bool => is_string($path) && $path !== '')
            ->unique()
            ->values();

        $unsafeRejected = $rawPaths->reject(fn ($path): bool => $this->isManagedPath($path))->count();
        $paths = $rawPaths->filter(fn ($path): bool => $this->isManagedPath($path))->values();

        if ($dryRun) {
            $this->info('Dry run: no files will be copied or deleted.');
        }

        $copied = 0;
        $identical = 0;
        $alreadyPresent = 0;
        $conflicts = 0;
        $missing = 0;
        $failures = 0;

        foreach ($paths as $path) {
            try {
                $sourceExists = $source->exists($path);
                $destinationExists = $destination->exists($path);

                if ($destinationExists && ! $sourceExists) {
                    $alreadyPresent++;

                    continue;
                }

                if (! $sourceExists) {
                    $missing++;

                    continue;
                }

                if ($destinationExists) {
                    if ($this->checksum($source, $path) === $this->checksum($destination, $path)) {
                        $identical++;

                        if (! $dryRun && ! $source->delete($path)) {
                            $failures++;
                            $this->error("Failed to delete public copy after verification: {$path}");
                        }
                    } else {
                        $conflicts++;
                        $this->error("Conflict (checksum mismatch): {$path}");
                    }

                    continue;
                }

                if ($dryRun) {
                    $copied++;

                    continue;
                }

                $destination->put($path, $source->get($path));

                if (! $destination->exists($path) || $this->checksum($destination, $path) !== $this->checksum($source, $path)) {
                    $failures++;
                    $this->error("Verification failed after copy: {$path}");
                    $destination->delete($path);

                    continue;
                }

                if ($source->delete($path)) {
                    $copied++;
                } else {
                    $failures++;
                    $this->error("Failed to delete public copy after verification: {$path}");
                }
            } catch (Throwable $exception) {
                $failures++;
                $this->error('Failed to migrate '.$path.': '.$exception::class);
            }
        }

        if ($dryRun) {
            $this->info("Dry run summary: {$copied} would migrate (public->private), {$identical} already in private (identical checksum), {$alreadyPresent} already in private only, {$conflicts} destination conflicts (checksum mismatch), {$missing} missing on public, {$unsafeRejected} unsafe paths rejected, {$failures} failures.");
        } else {
            $this->info("Private media migration finished: {$copied} copied, {$identical} already identical in private (source removed), {$alreadyPresent} already in private only, {$conflicts} conflicts kept, {$missing} missing on public, {$unsafeRejected} unsafe paths rejected, {$failures} failures.");
        }

        return $failures === 0 && $conflicts === 0 && $unsafeRejected === 0 ? self::SUCCESS : self::FAILURE;
    }

    private function checksum(Filesystem $disk, string $path): string
    {
        $stream = $disk->readStream($path);

        if ($stream === false) {
            throw new RuntimeException('Unable to read file for checksum.');
        }

        try {
            $context = hash_init('sha256');

            while (! feof($stream)) {
                $chunk = fread($stream, 8192);

                if ($chunk === false) {
                    throw new RuntimeException('Unable to read file chunk for checksum.');
                }

                hash_update($context, $chunk);
            }

            return hash_final($context);
        } finally {
            fclose($stream);
        }
    }

    private function isManagedPath(string $path): bool
    {
        if ($path !== trim($path) || str_contains($path, '\\') || str_contains($path, "\0") || str_contains($path, '..') || str_starts_with($path, '/')) {
            return false;
        }

        return str_starts_with($path, 'stories/') || str_starts_with($path, 'chat/messages/');
    }
}
