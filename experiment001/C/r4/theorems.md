# Release 4 — Lean theorem statements (written before implementation changes)

All statements concern the actual functions/types in `Weather/Cache.lean`.
Release 4 adds `staleMaxAgeMs = 60000` and `FeedCache.toStateAt : FeedCache α → Nat → FeedState α`
(the time-aware public projection used by `resolveFeed`), which suppresses stale
cached data once its age since `lastSuccessMonoMs` is at least 60000 ms.
`FeedCache.toState` and prior theorems remain unchanged for compatibility.

1. `staleMaxAgeMs_eq`: `staleMaxAgeMs = 60000`.

2. `toStateAt_stale_aged_suppressed`: For every `c nowMs value ms` with
   `c.lastGood = some value`, `c.lastError = some e`, `c.lastSuccessMonoMs = some ms`,
   and `ms + 60000 ≤ nowMs`,
   `c.toStateAt nowMs` has `status = .unavailable`, `data = none`,
   `lastSuccessAt = c.lastSuccessAt`, `error = some e`.

3. `toStateAt_stale_exact_boundary_suppressed`: specialization of item 2 at
   `nowMs = ms + 60000`: status is `.unavailable` and data is `none`
   (inclusive age threshold).

4. `toStateAt_stale_recent_preserved`: For every `c nowMs value ms` with
   `c.lastGood = some value`, `c.lastError = some e`, `c.lastSuccessMonoMs = some ms`,
   and `nowMs < ms + 60000`,
   `c.toStateAt nowMs` has `status = .stale`, `data = some value`,
   `lastSuccessAt = c.lastSuccessAt`, `error = some e`.

5. `toStateAt_no_good_unavailable`: When `c.lastGood = none`,
   `c.toStateAt nowMs` has `status = .unavailable` and `data = none`
   (prior requirement preserved; suppression does not change cache).

6. `toStateAt_no_error_fresh`: When `c.lastError = none` and
   `c.lastGood = some value`, `c.toStateAt nowMs` has `status = .fresh`,
   `data = some value`, `lastSuccessAt = c.lastSuccessAt`, `error = none`
   (freshness semantics preserved; suppression applies to stale cached data).

7. `toStateAt_is_pure_cache_retained`: `c.toStateAt nowMs` does not alter `c`;
   formally the projection is a function of `c` only, so suppressed stale data
   remains available in the retained cache (`c.lastGood = some value`).

8. `applyResult_error_aged_suppression`: After a failed refresh at `nowMs` of a
   cache whose `lastGood = some value` and `lastSuccessMonoMs = some ms` with
   `ms + 60000 ≤ nowMs`, `applyResult` retains `lastGood = some value`,
   `lastSuccessAt`, `lastSuccessMonoMs`, records `lastError = some err`, and
   `toStateAt nowMs` is `.unavailable` with `data = none`.

9. `resolveFeed_guard_backoff_blocks_with_aged_stale` (preserved guard):
   For a cache failing at `failMs` with count `n`, `forceRefresh = false`, and
   `nowMs < failMs + backoffMs n`, the reuse guard
   `(!false && !cache.needsRefresh nowMs ttlMs) = true`, so `resolveFeed`
   reuses the retained cache and `toStateAt nowMs` still suppresses aged stale
   data (even during backoff).

10. `toStateAt_force_refresh_independent`: `toStateAt` does not depend on
    `forceRefresh` or `ttlMs`; the suppression condition is solely age
    `ms + 60000 ≤ nowMs` plus presence of stale data/error.

11. Preserved prior theorems: `applyResult_error_preserves`,
    `applyResult_error_with_good_is_stale`, `applyResult_error_without_good_is_unavailable`,
    `backoffMs_values`, `backoffMs_bounds`, `backoffMs_doubles_until_cap`,
    `applyResult_ok_fresh`, `applyResult_ok_resets_backoff`,
    `applyResult_error_records_backoff`, `needsRefresh_false_iff_fresh`,
    `needsRefresh_error_iff_deadline`, `applyResult_error_not_immediate`,
    `applyResult_error_empty_backoff_1000`, `applyResult_error_twice_doubles`,
    `applyResult_ok_after_failure_clears_backoff`,
    `resolveFeed_guard_force_bypasses_backoff`, `resolveFeed_guard_backoff_blocks`.
