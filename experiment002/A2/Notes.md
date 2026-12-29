# SDLC trial A2 notes

## Changes
- `Weather/Cache.lean`: added `Weather.resolveShared` with the requested signature.
- Added `requestSeq` / `committedSeq` metadata fields (default `0`) to `FeedCache`.
- `applyResult` now updates the existing record for `.ok`, preserving shared sequence metadata while keeping all existing cache behavior.
- Uses `Std.BaseMutex` only to protect short cache snapshot/sequence/commit sections; upstream `fetch` executes outside the lock so fetches overlap.
- Refresh requests receive a monotonically increasing start sequence. A result commits only when its sequence exceeds `committedSeq`, so a late older request cannot overwrite a newer committed result. Rejected late requests return the current shared state.
- `Test.lean`: added shared-cache TTL/force/stale-age/backoff/recovery tests and overlap/ordering tests (including late older success vs newer success/failure, both fetches active concurrently, and newer finishing later).

## Decisions
- Ordering is by request start sequence, not completion order.
- On rejection, the older request returns the latest committed cache state converted at its captured `nowMs` rather than its discarded fetch result.
- Kept `resolveFeed` signature and behavior intact.

## QA
- No `sorry`, `axiom`, or `unsafe` in `Weather/Cache.lean` or `Test.lean`.
- Checked existing resolveFeed tests remain passing.
- Inspected race paths: snapshot/increment and commit are both under the same mutex; fetch is outside the mutex.

## Limitations
- One process-wide mutex covers critical sections for all shared feeds (fetches still overlap); not a per-cache lock.
- No in-flight request deduplication or cancellation; overlapping callers each perform their own fetch by design.
- Sequence numbers are unbounded `Nat` values; no wrap handling needed in practice.
- If `fetch` raises an IO exception, no result is committed and the reserved sequence is skipped (safe, no stale overwrite).

## Check results
- `lake build Weather.Cache` — passed.
- `lake env lean --run Test.lean` — passed, `ALL TESTS PASSED`.
