# Release 1 — Lean theorem statements (written before implementation changes)

All statements concern the actual functions in `Weather/Cache.lean`.

1. `applyResult_error_preserves`:
   For every `c : FeedCache α`, `nowMs : Nat`, `err : String`,
   `timestampOf : α → String`:
   `(c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood`
   ∧ `...lastSuccessAt = c.lastSuccessAt`
   ∧ `...lastSuccessMonoMs = c.lastSuccessMonoMs`
   ∧ `...lastError = some err`.

2. `applyResult_ok_fresh`:
   For every `c`, `nowMs`, `value`, `timestampOf`:
   `(c.applyResult nowMs (.ok value) timestampOf).toState.status = .fresh`
   ∧ `...data = some value`
   ∧ `...lastSuccessAt = some (timestampOf value)`
   ∧ `...lastError = none`
   ∧ `...lastSuccessMonoMs = some nowMs`.

3. `applyResult_error_with_good_is_stale`:
   If `c.lastGood = some value`, then after applying `.error err`,
   `toState.status = .stale`, `toState.data = some value`,
   `toState.lastSuccessAt = c.lastSuccessAt`, `toState.error = some err`,
   and `lastSuccessMonoMs` is unchanged.

4. `applyResult_error_without_good_is_unavailable`:
   If `c.lastGood = none`, then after applying `.error err`,
   `toState.status = .unavailable`, `toState.data = none`,
   `toState.lastSuccessAt = c.lastSuccessAt`, `toState.error = some err`,
   and `lastSuccessMonoMs` is unchanged.

5. `needsRefresh_false_iff_fresh`:
   `c.needsRefresh nowMs ttlMs = false` iff there exist `value ms` with
   `c.lastGood = some value`, `c.lastSuccessMonoMs = some ms`,
   `ms ≤ nowMs`, and `nowMs - ms < ttlMs`.

6. `needsRefresh_true_iff`:
   `c.needsRefresh nowMs ttlMs = true` iff either `lastGood = none`,
   or `lastSuccessMonoMs = none`, or `nowMs < ms`,
   or `nowMs - ms ≥ ttlMs` (for `lastSuccessMonoMs = some ms`).
