# Release 1 contracts (written before implementation changes)

## Scope
Lean 4 weather cache (`Weather.Cache`). Preserve prior public API and `Weather.Domain`
unchanged unless directly superseded by this release.

## Requirements
R1. Keep `resolveFeed`'s existing public signature and meaning:
`resolveFeed {α} (cache : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
(fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedCache α × FeedState α)`.

R2. A cached good value is fresh while its monotonic success time is within the TTL:
`successMs ≤ nowMs` and `nowMs - successMs < ttlMs`. TTL 0 always requires refresh.
A clock observation earlier than the stored success time must trigger refresh.

R3. Successful refresh stores the new value, its timestamp and the current monotonic
time, and clears any prior error; resulting state is `fresh`.

R4. Failed refresh never discards the last good value, its `lastSuccessAt`, or its
`lastSuccessMonoMs`. It records the error. If a last good value exists the public
state is `stale` with that data and last-success timestamp; otherwise it is
`unavailable` with no data. An uninitialized failure keeps `lastSuccessAt` absent.

R5. A failed refresh leaves the cache needing a retry on the next non-forced request
(the failure is recorded), even if the last success is still within TTL. Until a
retry succeeds, such a request returns the preserved stale/unavailable state.

R6. `forceRefresh = true` bypasses freshness checks, but a failure still falls back
to stale (or unavailable) data and preserves prior good data and times.

R7. Public types, fields, helper names, `FeedCaches`, timestamp helpers, and all of
`Weather.Domain` remain source-compatible.

## Non-goals / limitations
No formal proofs. No network I/O, real clock access, persistence, or concurrency.
Tests are executable examples in `Test.lean`; caching is per-process only.
