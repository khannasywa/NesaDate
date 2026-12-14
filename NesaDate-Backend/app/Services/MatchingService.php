<?php

namespace App\Services;

use App\Models\BlockedUser;
use App\Models\Like;
use App\Models\MatchModel;
use App\Models\Pass;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class MatchingService
{
    /**
     * Record a like, restore a withdrawn like, and activate the match when mutual.
     *
     * @return array{like: Like, match: MatchModel|null, created: bool}
     */
    public function like(User $sender, User $receiver): array
    {
        return DB::transaction(function () use ($sender, $receiver): array {
            $created = false;

            $like = Like::query()
                ->where('sender_id', $sender->id)
                ->where('receiver_id', $receiver->id)
                ->lockForUpdate()
                ->first();

            if ($like === null) {
                $created = true;

                try {
                    $like = Like::create([
                        'sender_id' => $sender->id,
                        'receiver_id' => $receiver->id,
                    ]);
                } catch (UniqueConstraintViolationException) {
                    $created = false;
                    $like = Like::query()
                        ->where('sender_id', $sender->id)
                        ->where('receiver_id', $receiver->id)
                        ->firstOrFail();
                }
            } elseif ($like->withdrawn_at !== null) {
                $like->withdrawn_at = null;
                $like->save();
            }

            $isMutual = Like::query()
                ->active()
                ->where('sender_id', $receiver->id)
                ->where('receiver_id', $sender->id)
                ->exists();

            return [
                'like' => $like,
                'match' => $isMutual ? $this->activateMatch($sender, $receiver) : null,
                'created' => $created,
            ];
        });
    }

    /**
     * Store a pass for the given target.
     *
     * @return array{pass: Pass, created: bool}
     */
    public function pass(User $user, User $target): array
    {
        $pass = Pass::firstOrCreate([
            'user_id' => $user->id,
            'passed_user_id' => $target->id,
        ]);

        return ['pass' => $pass, 'created' => $pass->wasRecentlyCreated];
    }

    /**
     * Unmatch the pair and withdraw both likes so a re-match can reuse the row.
     */
    public function unmatch(MatchModel $match, User $actor): MatchModel
    {
        return DB::transaction(function () use ($match, $actor): MatchModel {
            $match->refresh();

            $otherId = $match->user_low_id === $actor->id
                ? $match->user_high_id
                : $match->user_low_id;

            $this->withdrawLikesBetween($actor->id, $otherId);

            if ($match->status === 'active') {
                $match->status = 'unmatched';
                $match->unmatched_at = now();
                $match->unmatched_by = $actor->id;
                $match->save();
            }

            return $match;
        });
    }

    /**
     * Block a user and stop every interaction between both accounts.
     *
     * @return array{block: BlockedUser, created: bool}
     */
    public function block(User $blocker, User $blocked, ?string $reason): array
    {
        return DB::transaction(function () use ($blocker, $blocked, $reason): array {
            $block = BlockedUser::firstOrCreate(
                ['blocker_id' => $blocker->id, 'blocked_id' => $blocked->id],
                ['reason' => $reason],
            );

            $this->withdrawLikesBetween($blocker->id, $blocked->id);
            $this->deactivateMatchBetween($blocker->id, $blocked->id, $blocker->id);

            return ['block' => $block, 'created' => $block->wasRecentlyCreated];
        });
    }

    public function isBlockedBetween(User $first, User $second): bool
    {
        return BlockedUser::query()
            ->where(function ($query) use ($first, $second): void {
                $query->where('blocker_id', $first->id)
                    ->where('blocked_id', $second->id);
            })
            ->orWhere(function ($query) use ($first, $second): void {
                $query->where('blocker_id', $second->id)
                    ->where('blocked_id', $first->id);
            })
            ->exists();
    }

    /**
     * Every user id that is blocked in either direction.
     *
     * @return Collection<int, int>
     */
    public function blockedUserIdsFor(User $user): Collection
    {
        return BlockedUser::query()
            ->where('blocker_id', $user->id)
            ->pluck('blocked_id')
            ->merge(
                BlockedUser::query()
                    ->where('blocked_id', $user->id)
                    ->pluck('blocker_id'),
            )
            ->unique()
            ->values();
    }

    /**
     * Create or reactivate the canonical match row for a pair.
     */
    public function activateMatch(User $first, User $second): MatchModel
    {
        $lowId = min($first->id, $second->id);
        $highId = max($first->id, $second->id);

        $attributes = [
            'status' => 'active',
            'matched_at' => now(),
            'unmatched_at' => null,
            'unmatched_by' => null,
        ];

        $match = MatchModel::query()
            ->where('user_low_id', $lowId)
            ->where('user_high_id', $highId)
            ->lockForUpdate()
            ->first();

        if ($match !== null) {
            if ($match->status !== 'active') {
                $match->fill($attributes)->save();
            }

            return $match;
        }

        try {
            return MatchModel::create([
                'user_low_id' => $lowId,
                'user_high_id' => $highId,
                ...$attributes,
            ]);
        } catch (UniqueConstraintViolationException) {
            $match = MatchModel::query()
                ->where('user_low_id', $lowId)
                ->where('user_high_id', $highId)
                ->firstOrFail();

            if ($match->status !== 'active') {
                $match->fill($attributes)->save();
            }

            return $match;
        }
    }

    private function withdrawLikesBetween(int $firstId, int $secondId): void
    {
        Like::query()
            ->whereNull('withdrawn_at')
            ->where(function ($query) use ($firstId, $secondId): void {
                $query->where(function ($query) use ($firstId, $secondId): void {
                    $query->where('sender_id', $firstId)
                        ->where('receiver_id', $secondId);
                })->orWhere(function ($query) use ($firstId, $secondId): void {
                    $query->where('sender_id', $secondId)
                        ->where('receiver_id', $firstId);
                });
            })
            ->update(['withdrawn_at' => now()]);
    }

    private function deactivateMatchBetween(int $firstId, int $secondId, int $actorId): void
    {
        MatchModel::query()
            ->where('user_low_id', min($firstId, $secondId))
            ->where('user_high_id', max($firstId, $secondId))
            ->where('status', 'active')
            ->update([
                'status' => 'unmatched',
                'unmatched_at' => now(),
                'unmatched_by' => $actorId,
                'updated_at' => now(),
            ]);
    }
}
