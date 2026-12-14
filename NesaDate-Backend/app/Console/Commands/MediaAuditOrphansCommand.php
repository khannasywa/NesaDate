<?php

namespace App\Console\Commands;

use App\Models\Message;
use App\Models\Story;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Storage;

#[Signature('media:audit-orphans {--show-paths : List relative paths per category} {--limit=20 : Max paths shown per category with --show-paths}')]
#[Description('Read-only inventory of managed media files across private/public disks (no deletions or moves)')]
class MediaAuditOrphansCommand extends Command
{
    /**
     * @var array<int, string>
     */
    private const MANAGED_PREFIXES = ['stories/', 'chat/messages/'];

    private int $readFailures = 0;

    public function handle(): int
    {
        $this->readFailures = 0;
        $privateDisk = Storage::disk('private');
        $publicDisk = Storage::disk('public');

        $referencedByNonTrashed = $this->referencedPathsNonTrashed();
        $referencedByTrashedOnly = $this->referencedPathsTrashedOnly($referencedByNonTrashed);

        $allReferenced = $referencedByNonTrashed->merge($referencedByTrashedOnly)->unique()->values();
        $unsafeDbPaths = $this->unsafeReferencedPaths();

        $filesPrivate = $this->listManagedFiles($privateDisk);
        $filesPublic = $this->listManagedFiles($publicDisk);

        $counts = [
            'active_referenced_private' => 0,
            'active_referenced_public' => 0,
            'trashed_only_referenced_private' => 0,
            'trashed_only_referenced_public' => 0,
            'orphan_private' => 0,
            'orphan_public' => 0,
        ];

        $byCategory = [
            'active_referenced_private' => [],
            'active_referenced_public' => [],
            'trashed_only_referenced_private' => [],
            'trashed_only_referenced_public' => [],
            'orphan_private' => [],
            'orphan_public' => [],
        ];

        foreach ($filesPrivate as $path) {
            if ($referencedByNonTrashed->contains($path)) {
                $counts['active_referenced_private']++;
                $byCategory['active_referenced_private'][] = $path;
            } elseif ($referencedByTrashedOnly->contains($path)) {
                $counts['trashed_only_referenced_private']++;
                $byCategory['trashed_only_referenced_private'][] = $path;
            } else {
                $counts['orphan_private']++;
                $byCategory['orphan_private'][] = $path;
            }
        }

        foreach ($filesPublic as $path) {
            if ($referencedByNonTrashed->contains($path)) {
                $counts['active_referenced_public']++;
                $byCategory['active_referenced_public'][] = $path;
            } elseif ($referencedByTrashedOnly->contains($path)) {
                $counts['trashed_only_referenced_public']++;
                $byCategory['trashed_only_referenced_public'][] = $path;
            } else {
                $counts['orphan_public']++;
                $byCategory['orphan_public'][] = $path;
            }
        }

        // Missing referenced media: referenced in DB but file not found on either disk
        $missingReferenced = 0;
        $missingPaths = [];
        foreach ($allReferenced as $refPath) {
            try {
                $exists = $privateDisk->exists($refPath) || $publicDisk->exists($refPath);
            } catch (\Throwable) {
                $this->readFailures++;
                $exists = false;
            }
            if (! $exists) {
                $missingReferenced++;
                $missingPaths[] = $refPath;
            }
        }

        $this->info('Media audit (read-only). No files were changed.');
        $this->line('Managed prefixes: '.implode(', ', self::MANAGED_PREFIXES));
        $this->newLine();
        $this->line('1) Active referenced media (non-trashed DB records): '.$referencedByNonTrashed->count());
        $this->line('2) Trashed-only referenced media (only trashed DB records): '.$referencedByTrashedOnly->count());
        $this->line('3) Truly orphan media (no DB reference): private '.$counts['orphan_private'].', public '.$counts['orphan_public'].' (total '.($counts['orphan_private'] + $counts['orphan_public']).')');
        $this->line('4) Legacy public media (referenced, found on public disk): '.($counts['active_referenced_public'] + $counts['trashed_only_referenced_public']));
        $this->line('5) Missing referenced media (in DB, not found on private/public): '.$missingReferenced);
        $this->line('6) Unsafe/unmanaged DB media_path entries (rejected): '.$unsafeDbPaths->count());
        $this->newLine();
        $this->line('7) Filesystem read failures (managed prefixes): '.$this->readFailures);
        $this->newLine();
        $this->line('By disk (managed prefixes; files outside them are excluded):');
        $this->line('  Private - active: '.$counts['active_referenced_private'].', trashed-only: '.$counts['trashed_only_referenced_private'].', orphan: '.$counts['orphan_private']);
        $this->line('  Public  - active (legacy): '.$counts['active_referenced_public'].', trashed-only (legacy): '.$counts['trashed_only_referenced_public'].', orphan: '.$counts['orphan_public']);
        $this->newLine();
        $this->line('Private disk (managed prefixes):');
        $this->line('  - active-referenced files: '.$counts['active_referenced_private']);
        $this->line('  - trashed-only-referenced files: '.$counts['trashed_only_referenced_private']);
        $this->line('  - unreferenced/orphan files: '.$counts['orphan_private']);
        $this->newLine();
        $this->line('Public disk (managed prefixes, legacy):');
        $this->line('  - active-referenced files (legacy, should migrate): '.$counts['active_referenced_public']);
        $this->line('  - trashed-only-referenced files (legacy): '.$counts['trashed_only_referenced_public']);
        $this->line('  - unreferenced/orphan files: '.$counts['orphan_public']);

        if ($this->option('show-paths')) {
            $limit = max(0, (int) $this->option('limit'));

            $this->newLine();
            $this->line("Relative paths (max {$limit} per category):");

            foreach ($byCategory as $category => $categoryPaths) {
                $this->line("  [{$category}]");
                foreach (array_slice($categoryPaths, 0, $limit) as $categoryPath) {
                    $this->line('    '.$categoryPath);
                }
                if (count($categoryPaths) > $limit) {
                    $this->line('    ... and '.(count($categoryPaths) - $limit).' more');
                }
            }

            $this->line('  [missing_referenced]');
            foreach (array_slice($missingPaths, 0, $limit) as $missingPath) {
                $this->line('    '.$missingPath);
            }
            if (count($missingPaths) > $limit) {
                $this->line('    ... and '.(count($missingPaths) - $limit).' more');
            }

            $this->line('  [unsafe_rejected]');
            foreach (array_slice($unsafeDbPaths->all(), 0, $limit) as $unsafePath) {
                $this->line('    '.$unsafePath);
            }
            if ($unsafeDbPaths->count() > $limit) {
                $this->line('    ... and '.($unsafeDbPaths->count() - $limit).' more');
            }
        }

        return self::SUCCESS;
    }

    /**
     * @return Collection<int, string>
     */
    private function referencedPathsNonTrashed()
    {
        $storyPaths = Story::query()->whereNull('deleted_at')->pluck('media_path');
        $messagePaths = Message::query()->whereNull('deleted_at')->pluck('media_path');

        return $storyPaths->merge($messagePaths)
            ->filter(fn ($path): bool => is_string($path) && $this->isManagedPath($path))
            ->unique()
            ->values();
    }

    /**
     * @return Collection<int, string>
     */
    private function referencedPathsTrashedOnly($referencedByNonTrashed)
    {
        $storyPaths = Story::query()->onlyTrashed()->pluck('media_path');
        $messagePaths = Message::query()->onlyTrashed()->pluck('media_path');

        return $storyPaths->merge($messagePaths)
            ->filter(fn ($path): bool => is_string($path) && $this->isManagedPath($path) && ! $referencedByNonTrashed->contains($path))
            ->unique()
            ->values();
    }

    /**
     * @return Collection<int, string>
     */
    private function unsafeReferencedPaths()
    {
        $all = Story::query()->withTrashed()->pluck('media_path')
            ->merge(Message::query()->withTrashed()->pluck('media_path'))
            ->filter(fn ($path): bool => is_string($path) && $path !== '');

        return $all->filter(fn ($path): bool => ! $this->isManagedPath($path))->unique()->values();
    }

    /**
     * @return array<int, string>
     */
    private function listManagedFiles($disk): array
    {
        $files = [];
        foreach (self::MANAGED_PREFIXES as $prefix) {
            try {
                foreach ($disk->allFiles($prefix) as $file) {
                    if ($this->isManagedPath($file)) {
                        $files[] = $file;
                    }
                }
            } catch (\Throwable) {
                $this->readFailures++;

                continue;
            }
        }

        return array_values(array_unique($files));
    }

    private function isManagedPath(string $path): bool
    {
        if ($path !== trim($path) || str_contains($path, '\\') || str_contains($path, "\0") || str_contains($path, '..')) {
            return false;
        }

        foreach (self::MANAGED_PREFIXES as $prefix) {
            if (str_starts_with($path, $prefix)) {
                return true;
            }
        }

        return false;
    }
}
