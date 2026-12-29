# Notes — B2 `Weather.resolveShared`

## Decision summary
- Added two sequencing fields to `FeedCache`: `nextSeq` (monotonic request reservation counter) and `lastCommittedSeq` (highest committed sequence), both defaulting to `0`.
- `resolveShared` samples `now` once, then atomically reserves a refresh sequence via `IO.Ref.modifyGet` only when `forceRefresh` or `needsRefresh` requires a fetch. Cache hits perform no upstream call.
- `fetch` executes outside the reference update, so overlapping fetches are allowed.
- Commit uses one atomic `modifyGet`: apply the result only if `seq > lastCommittedSeq`; accepted outcomes use `applyResult` and record the new committed sequence. Rejected late outcomes leave the cache unchanged and return the latest committed state rendered at this request's sampled `nowMs` via `toStateAt`.
- `applyResult` success now uses record update syntax to preserve the sequencing fields. `resolveFeed` signature and TTL/force/stale/backoff behavior remain unchanged.

## QA and tests
- Extended `Test.lean` with deterministic overlap tests gated by `IO.Promise`:
  - Two overlapping successes: older finishes last and cannot overwrite newer committed value/timestamp.
  - Older success finishing after newer failure: failure and prior good value preserved.
  - Older failure finishing after newer success: success preserved and failure metadata not recorded.
  - Fresh cache hit through `resolveShared` makes no upstream call.
- Existing `resolveFeed` regression tests still pass.

## Limitations
- Request ordering is by fetch-start sequence; last-committed-wins rejects any older completion even if its value would be preferable (intentional stale-response protection).
- Sequence counters live in `FeedCache` and grow monotonically with `Nat` (no wraparound handling).
- Tests verify concurrent interleavings with promise-controlled tasks rather than stress/random scheduling loops.
- No formal proofs added, per task scope.

## Check results
- `lake build Weather.Cache` — PASS (completed successfully).
- `lake env lean --run Test.lean` — PASS (`ALL TESTS PASSED`, including all new r5 overlap checks).
- No changes made to `Weather/Domain.lean` or build configuration; no `sorry`, axioms, or `unsafe` introduced.
