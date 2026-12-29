# Release 4 contracts (written before implementation changes)

These prose contracts preserve all release-1, release-2, and release-3 requirements
unless explicitly superseded.

## Scope
Lean 4 weather cache (`Weather/Cache.lean`) and executable example tests in
`Test.lean`. `Weather/Domain.lean` and the public `resolveFeed` signature remain
unchanged.

## Requirements
R1. Preserve the public signature and meaning:
`resolveFeed {α} (cache : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
(fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedCache α × FeedState α)`.

R2 (preserved release 1/2). A cached good value with no recorded failure is fresh only
while monotonic time is within TTL (`successMs ≤ nowMs` and `nowMs - successMs < ttlMs`).
TTL 0 or a clock observation earlier than the stored success time requires refresh.

R3 (preserved). Successful refresh stores the new value, its timestamp and current
monotonic time, clears any prior error, resets backoff state, and yields `fresh`.

R4 (preserved). Failed refresh never discards last good value, `lastSuccessAt`, or
`lastSuccessMonoMs`; it records the error, failure monotonic time, and increments the
consecutive failure count. With prior good data the state is `stale` with that data and
timestamp (subject to R9); without one it is `unavailable` with no data and no invented
success timestamp.

R5 (preserved release 3). Retry uses exponential backoff from the failed attempt:
1000, 2000, 4000, then capped at 8000 ms. The retry deadline is inclusive
(`nowMs ≥ failedAtMs + delayMs`). Non-forced waits return the cache unchanged and do
not fetch while backoff is active. `forceRefresh = true` bypasses TTL and active
backoff while failures still update backoff normally. Success resets backoff so the
next failure starts at 1000 ms. Cold-cache failures also use backoff.

R6 (preserved). `forceRefresh = true` bypasses freshness checks; failure still falls
back to stale or unavailable state while preserving cache data and times (subject to
R9).

R7 (preserved). Keep public types, field names, helpers (`needsRefresh`, `toState`,
`applyResult`), `FeedCaches`, timestamp helpers, and `Weather.Domain` source
compatibility. New fields retain defaults.

R8 (preserved). `FeedCache.needsRefresh cache nowMs ttlMs` reflects fetch eligibility:
true when TTL expired, clock rolled back, or a failure's backoff deadline passed; false
while backoff is active or cache is fresh.

R9 (release 4 focus). Stale fallback data expires for display at age ≥ 60000 ms.
When the effective feed state would be `stale` because an error is recorded with prior
good data, and `nowMs ≥ lastSuccessMonoMs` and
`nowMs - lastSuccessMonoMs ≥ 60000`, `resolveFeed` returns a state with
`status := .unavailable`, `data := none`, preserving the cached `lastSuccessAt` and
`error` fields in that state. The returned `FeedCache` is retained unchanged: its
`lastGood`, success timestamps, error, and backoff metadata are not cleared or
rewritten by suppression. The cutoff is inclusive at 60000 ms (59999 ms still shows
stale data). Suppression applies both to freshly recorded failures and to non-forced
waits during active backoff, and to forced failures. Clock rollback is not suppression.
Fresh entries and entries without good data are unaffected. `toState` retains its
existing behavior; a new `FeedCache.toStateAt cache nowMs` performs the age-aware
projection used by `resolveFeed`.

## Non-goals / limitations
No formal proofs, network I/O, real clock access, persistence, or concurrency. Only
typed `Except String` fetch failures are modeled. Tests are executable examples in
`Test.lean`; state is per-process.
