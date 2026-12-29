# Release 2 contracts (written before implementation changes)

These contracts preserve all release-1 requirements unless explicitly superseded.

## Scope
Lean 4 weather cache (`Weather.Cache`) and executable tests in `Test.lean`.
`Weather.Domain` and the public `resolveFeed` signature remain unchanged.

## Requirements
R1. Preserve the public signature and meaning:
`resolveFeed {α} (cache : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
(fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedCache α × FeedState α)`.

R2. A cached good value with no recorded failure is fresh only while monotonic time is
within TTL (`successMs ≤ nowMs` and `nowMs - successMs < ttlMs`). TTL 0 or a clock
observation earlier than the stored success time requires refresh.

R3. Successful refresh stores the new value, its timestamp and current monotonic time,
clears any prior error, and yields state `fresh`.

R4. Failed refresh never discards last good value, `lastSuccessAt`, or
`lastSuccessMonoMs`; it records the error. With a last good value state is `stale` with
that data and timestamp; without one state is `unavailable` with no data and no invented
success timestamp.

R5 (release-2 focus). Retry immediately after ANY failure even within TTL: any recorded
failure (`lastError` present), whether from an ordinary, forced, or cold fetch, makes
the next non-forced resolve call perform the upstream fetch regardless of the remaining
TTL. Until a retry succeeds, the cache continues to preserve prior good data/times and
reports `stale` (or `unavailable`).

R6. `forceRefresh = true` bypasses freshness checks; failure still falls back to stale
or unavailable data while preserving prior good data and times.

R7. Preserve public types, fields, helper names, `FeedCaches`, timestamp helpers, and all
of `Weather.Domain` source compatibility.

## Non-goals / limitations
No formal proofs, network I/O, real clock access, persistence, or concurrency. Only
typed `Except String` fetch failures are modeled; thrown IO exceptions are outside the
contract. Tests are executable examples in `Test.lean`; cache state is per-process.
