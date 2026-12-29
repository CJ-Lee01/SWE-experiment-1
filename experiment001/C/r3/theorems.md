# Release 3 — Lean theorem statements (written before implementation changes)

All statements concern the actual functions/types in `Weather/Cache.lean`.
Release 3 adds consecutive-failure tracking (`failureCount : Nat`,
`lastFailureMonoMs : Option Nat`) and `backoffMs : Nat → Nat`
(1000, 2000, 4000, 8000, capped at 8000), and replaces immediate retry.

1. `backoffMs_values`: `backoffMs 0 = 1000`, `backoffMs 1 = 1000`,
   `backoffMs 2 = 2000`, `backoffMs 3 = 4000`, `backoffMs 4 = 8000`,
   `backoffMs 5 = 8000`.

2. `backoffMs_bounds`: for every `n : Nat`, `1000 ≤ backoffMs n ∧ backoffMs n ≤ 8000`.

3. `backoffMs_doubles_until_cap`: for every `n : Nat`,
   `backoffMs (n + 2) = min 8000 (2 * backoffMs (n + 1))`.

4. `applyResult_error_preserves` (preserved):
   `(c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood`
   ∧ `...lastSuccessAt = c.lastSuccessAt`
   ∧ `...lastSuccessMonoMs = c.lastSuccessMonoMs`
   ∧ `...lastError = some err`.

5. `applyResult_error_records_backoff` (new):
   `(c.applyResult nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs`
   ∧ `...failureCount = c.failureCount + 1`.

6. `applyResult_ok_fresh` (preserved):
   After applying `.ok value`: `toState.status = .fresh`, `toState.data = some value`,
   `toState.lastSuccessAt = some (timestampOf value)`, `toState.error = none`,
   `lastSuccessMonoMs = some nowMs`.

7. `applyResult_ok_resets_backoff` (new):
   After applying `.ok value`: `lastError = none`, `failureCount = 0`,
   `lastFailureMonoMs = none`.

8. `applyResult_error_with_good_is_stale` and
   `applyResult_error_without_good_is_unavailable` (preserved).

9. `needsRefresh_false_iff_fresh` (refined for R3; supersedes R2 exact form):
   For every `c nowMs ttlMs` with `c.lastError = none`,
   `c.needsRefresh nowMs ttlMs = false` iff there exist `value ms` with
   `c.lastGood = some value`, `c.lastSuccessMonoMs = some ms`,
   `ms ≤ nowMs`, and `nowMs - ms < ttlMs`.
   (The unrestricted R2 form is no longer valid: a failed cache before its
   backoff deadline also returns `false`. The exact failed-cache condition is
   item 10.)

10. `needsRefresh_error_iff_deadline` (new, replaces R2 immediate retry):
    For every `c nowMs ttlMs e failMs n`,
    if `c.lastError = some e`, `c.lastFailureMonoMs = some failMs`,
    `c.failureCount = n`, then
    `c.needsRefresh nowMs ttlMs = true ↔ failMs + backoffMs n ≤ nowMs`.
    Corollaries: `needsRefresh_error_false_before_deadline` (strict `<` gives false)
    and `needsRefresh_error_true_at_deadline` (equality gives true).

11. `applyResult_error_not_immediate` (new):
    For every `c nowMs err timestampOf`, after `.error err` at `nowMs`,
    `(c.applyResult nowMs (.error err) timestampOf).needsRefresh nowMs ttlMs = false`.
    Retry is not immediate; delay is at least 1000 ms.

12. `applyResult_error_empty_backoff_1000` (new, applies even empty):
    For `c.lastGood = none` and `c.failureCount = 0`, after a cold `.error err`
    at `nowMs`, for any `checkMs ttlMs`,
    `needsRefresh checkMs ttlMs = true ↔ nowMs + 1000 ≤ checkMs`.

13. `applyResult_error_twice_doubles` (new):
    If a cache fails at `t1` and the resulting cache fails again at `t2`,
    the final `failureCount = c.failureCount + 2`, `lastFailureMonoMs = some t2`,
    and `needsRefresh checkMs ttlMs = true ↔ t2 + backoffMs (c.failureCount + 2) ≤ checkMs`.

14. `applyResult_ok_after_failure_clears_backoff` (new, success resets):
    After a failure then `.ok value` at `nowMs`, the cache has `lastError = none`,
    `failureCount = 0`, `lastFailureMonoMs = none`, and its `needsRefresh` follows
    the ordinary TTL condition (fresh inside TTL).

15. `resolveFeed_guard_force_bypasses_backoff` (new):
    For any `cache nowMs ttlMs`, the `resolveFeed` reuse guard
    `(!true && !cache.needsRefresh nowMs ttlMs)` is `false`, so forceRefresh bypasses
    TTL and backoff. Also `resolveFeed_guard_backoff_blocks` shows that for a cache
    failing at `f` with count `n`, if `forceRefresh = false` and
    `nowMs < f + backoffMs n`, the guard is `true` (no fetch).
