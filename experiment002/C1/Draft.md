# Draft: Weather.resolveShared

## Theorem statements (written before implementation)

Namespace `Weather.FeedCache`.

1. `backoffDelayMs_pos (n : Nat) (h : 0 < n) : 0 < backoffDelayMs n`
2. `backoffDelayMs_le_cap (n : Nat) : backoffDelayMs n <= 8000`
3. `applyResult_ok_fields {α : Type} (cache : FeedCache α) (nowMs : Nat) (value : α) (timestampOf : α → String) :`
   `let next := applyResult cache nowMs (.ok value) timestampOf`
   `next.lastGood = some value ∧ next.lastSuccessAt = some (timestampOf value) ∧ next.lastSuccessMonoMs = some nowMs ∧ next.lastError = none ∧ next.lastFailureMonoMs = none ∧ next.failureCount = 0`
4. `applyResult_error_preserves_good {α : Type} (cache : FeedCache α) (nowMs : Nat) (err : String) (timestampOf : α → String) :`
   `let next := applyResult cache nowMs (.error err) timestampOf`
   `next.lastGood = cache.lastGood ∧ next.lastSuccessAt = cache.lastSuccessAt ∧ next.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧ next.lastError = some err ∧ next.lastFailureMonoMs = some nowMs ∧ next.failureCount = cache.failureCount + 1`
5. `applyResult_ok_not_suppressed {α : Type} (cache : FeedCache α) (nowMs queryMs : Nat) (value : α) (timestampOf : α → String) : (applyResult cache nowMs (.ok value) timestampOf).staleSuppressed queryMs = false`
6. `applyResult_ok_fresh_within_ttl {α : Type} (cache : FeedCache α) (nowMs : Nat) (value : α) (timestampOf : α → String) (ttlMs : Nat) (h : 0 < ttlMs) : (applyResult cache nowMs (.ok value) timestampOf).needsRefresh nowMs ttlMs = false`
7. `applyResult_error_backs_off {α : Type} (cache : FeedCache α) (nowMs : Nat) (err : String) (timestampOf : α → String) : (applyResult cache nowMs (.error err) timestampOf).needsRefresh nowMs 0 = false`
8. `staleSuppressed_iff {α : Type} (cache : FeedCache α) (nowMs : Nat) : cache.staleSuppressed nowMs = true ↔ ∃ value err successMs, cache.lastGood = some value ∧ cache.lastError = some err ∧ cache.lastSuccessMonoMs = some successMs ∧ nowMs >= successMs ∧ nowMs - successMs >= maxStaleAgeMs`
9. `toStateAt_suppressed {α : Type} (cache : FeedCache α) (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) : (cache.toStateAt nowMs).status = .unavailable ∧ (cache.toStateAt nowMs).data = none`

## resolveShared design

- Sequence numbers `nextRequestId` / `committedRequestId` are stored in `FeedCache` with defaults `0`.
- Starting an upstream fetch atomically reserves `id := nextRequestId + 1` only when the cache decision says a refresh is needed.
- On completion, the outcome is applied to the current cache and committed only if `id > committedRequestId`, in one atomic `modifyGet`. Thus a later-started request wins over an older one that finishes after it; if an older request finishes first, the newer one may still commit afterward.
- Non-refresh reads and public states use the same helpers (`needsRefresh`, `applyResult`, `toStateAt`) as `resolveFeed`, preserving TTL, force, stale age, and backoff behavior.
