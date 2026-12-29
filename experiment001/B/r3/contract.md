# Release 3 contracts (written before implementation changes)

These contracts preserve all release-1 and release-2 requirements unless explicitly
superseded.

## Scope
Lean 4 weather cache (`Weather/Cache.lean`) and executable tests in `Test.lean`.
`Weather.Domain` and the public `resolveFeed` signature remain unchanged.

## Requirements
R1. Preserve the public signature and meaning:
`resolveFeed {α} (cache : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
(fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedCache α × FeedState α)`.

R2. A cached good value with no recorded failure is fresh only while monotonic time is
within TTL (`successMs ≤ nowMs` and `nowMs - successMs < ttlMs`). TTL 0 or a clock
observation earlier than the stored success time requires refresh.

R3. Successful refresh stores the new value, its timestamp and current monotonic time,
clears any prior error, resets the backoff state (consecutive failure count to 0 and
no pending retry time), and yields state `fresh`.

R4. Failed refresh never discards last good value, `lastSuccessAt`, or
`lastSuccessMonoMs`; it records the error, the failure monotonic time and increments
the consecutive failure count. With a last good value state is `stale` with that data
and timestamp; without one state is `unavailable` with no data and no invented success
timestamp.

R5 (release-3 focus, supersedes release-2 immediate retry). Retry uses exponential
backoff measured from the failed attempt time:
- First failure schedules the next retry 1000 ms after the failure time.
- Each further consecutive failure doubles the delay: 1000, 2000, 4000, 8000 ms;
  delays are capped at 8000 ms (so failure 5 and later also use 8000 ms).
- The retry deadline is inclusive: a non-forced request fetches when
  `nowMs ≥ failedAtMs + delayMs`, and does not fetch when
  `nowMs < failedAtMs + delayMs`.
- While waiting on backoff, a non-forced resolve returns the cache unchanged (still
  recording the error and preserving prior good data/times), so state remains `stale`
  when prior good data exists and `unavailable` otherwise.
- `forceRefresh = true` bypasses both TTL and active backoff; its failure still
  follows R4 and increments/resets backoff as a normal failure.
- A success resets backoff so the next failure starts again at 1000 ms.
- Backoff applies even when the cache is empty (cold failure), so a cold failure
  within the backoff window does not refetch and remains `unavailable`.

R6. `forceRefresh = true` bypasses freshness checks; failure still falls back to stale
or unavailable data while preserving prior good data and times.

R7. Preserve public types, field names, helper names (`needsRefresh`, `toState`,
`applyResult`), `FeedCaches`, timestamp helpers, and all of `Weather.Domain` source
compatibility. New `FeedCache` fields must have defaults so existing record literals
and `{}` construction still compile.

R8. `FeedCache.needsRefresh cache nowMs ttlMs` reflects the full eligibility rule:
returns `true` when a fetch is due (TTL expiry, rollback, or failure whose backoff
deadline has passed), and `false` while a backoff is active or cache is fresh.

## Non-goals / limitations
No formal proofs, network I/O, real clock access, persistence, or concurrency. Only
typed `Except String` fetch failures are modeled; thrown IO exceptions are outside the
contract. Tests are executable examples in `Test.lean`; cache state is per-process.
