# A1 Notes

## Implemented
- Added `Weather.resolveShared` in `Weather/Cache.lean` using an `IO.Ref (FeedCache α)`.
- Extended `Test.lean` with concurrent overlap tests and sequential shared-path checks.

## Decisions
- Added two coordination counters to `FeedCache` with defaults (`requestSeq`, `committedSeq`) so the existing `IO.Ref (FeedCache α)` signature can order requests without changing `resolveFeed`.
- Each refresh reserves an increasing sequence number atomically via `modifyGet`.
- A refresh commits only when its sequence number is greater than `committedSeq`; otherwise it returns the currently committed state. This allows overlapping fetches while preventing a late older result from overwriting a newer committed result.
- `resolveFeed` is unchanged in signature and behavior. `applyResult` preserves the coordination counters.
- Fresh cache hits, TTL, `forceRefresh`, stale-age suppression, and failure backoff reuse the existing `FeedCache` logic.

## QA
- Built `Weather/Cache.lean` successfully with `lake build Weather.Cache`.
- Ran `lake env lean --run Test.lean`: all existing tests and new overlap tests passed (`ALL TESTS PASSED`, 164 PASS lines).
- Checked `Weather/Cache.lean` and `Test.lean` for `sorry`, `axiom`, and `unsafe`: none found.
- No changes to `Weather/Domain.lean` or `lakefile.toml`.

## Limitations
- Overlapping refreshes are not coalesced; each concurrent request performs its own fetch as required.
- Ordering is by request reservation sequence, not by wall-clock timestamp.
- Rejected late commits do not replace the returned cache and their callers observe the current committed feed state.
- Correctness relies on Lean's `IO.Ref.modifyGet` atomic update behavior under concurrent tasks.
