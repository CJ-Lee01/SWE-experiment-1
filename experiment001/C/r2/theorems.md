# Release 2 — Lean theorem statements (written before implementation changes)

All statements concern the actual functions in `Weather/Cache.lean`.
Release 2 adds: any recorded failure (`lastError = some _`) forces immediate retry,
even within TTL.

Prior release-1 universal properties are preserved, with the freshness characterization
strengthened to require `lastError = none`:

1. `applyResult_error_preserves` (unchanged):
   For every `c : FeedCache α`, `nowMs : Nat`, `err : String`,
   `timestampOf : α → String`:
   `(c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood`
   ∧ `...lastSuccessAt = c.lastSuccessAt`
   ∧ `...lastSuccessMonoMs = c.lastSuccessMonoMs`
   ∧ `...lastError = some err`.

2. `applyResult_ok_fresh` (unchanged):
   For every `c`, `nowMs`, `value`, `timestampOf`:
   `(c.applyResult nowMs (.ok value) timestampOf).toState.status = .fresh`
   ∧ `...data = some value`
   ∧ `...toState.lastSuccessAt = some (timestampOf value)`
   ∧ `...toState.error = none`
   ∧ `...lastSuccessMonoMs = some nowMs`.

3. `applyResult_error_with_good_is_stale` (unchanged):
   If `c.lastGood = some value`, after applying `.error err`: status `.stale`,
   data `some value`, `lastSuccessAt` and `lastSuccessMonoMs` unchanged,
   error `some err`.

4. `applyResult_error_without_good_is_unavailable` (unchanged):
   If `c.lastGood = none`, after applying `.error err`: status `.unavailable`,
   data `none`, `lastSuccessAt` and `lastSuccessMonoMs` unchanged, error `some err`.

5. `needsRefresh_false_iff_fresh` (refined, R2):
   `c.needsRefresh nowMs ttlMs = false` iff
   `c.lastError = none` and there exist `value ms` with
   `c.lastGood = some value`, `c.lastSuccessMonoMs = some ms`,
   `ms ≤ nowMs`, and `nowMs - ms < ttlMs`.

6. `needsRefresh_true_iff` (refined, R2):
   `c.needsRefresh nowMs ttlMs = true` iff
   `(∃ e, c.lastError = some e)` or `c.lastGood = none`,
   or `c.lastSuccessMonoMs = none`, or there exists `ms` with
   `c.lastSuccessMonoMs = some ms` and (`nowMs < ms` or `nowMs - ms ≥ ttlMs`).

7. `needsRefresh_of_error` (new, R2):
   For every `c`, `nowMs`, `ttlMs`, `e`,
   if `c.lastError = some e`, then `c.needsRefresh nowMs ttlMs = true`.
   In particular, a failed cache retries immediately even within TTL.

8. `applyResult_error_needsRefresh` (new, R2):
   For every `c`, `nowMs`, `err`, `timestampOf`, `checkMs`, `ttlMs`:
   `(c.applyResult nowMs (.error err) timestampOf).needsRefresh checkMs ttlMs = true`.

9. `resolveFeed_error_retries` (new, R2, IO-level property expressed over
   the pure step): After any failure state produced by `applyResult`, the
   `resolveFeed` guard `(!forceRefresh && !cache.needsRefresh nowMs ttlMs)`
   is false, so `resolveFeed` invokes `fetch` at the next request regardless
   of TTL and regardless of `forceRefresh`.
