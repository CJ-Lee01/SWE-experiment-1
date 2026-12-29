# Development decisions (role: developer)

- `FeedCache` gains `consecutiveFailures : Nat := 0` and
  `lastFailureMonoMs : Option Nat := none`; existing fields unchanged.
- `retryDelayMs failures`: 0 → 0, 1 → 1000, 2 → 2000, 3 → 4000, ≥4 → 8000
  (1000 doubling capped at 8000).
- `backoffActive cache nowMs`: true iff `lastError` is present, `lastFailureMonoMs`
  is known, `consecutiveFailures > 0`, and `nowMs < failedAt + retryDelayMs n`.
  Deadline equality is not active, so retry is inclusive.
- `needsRefresh`: first check `backoffActive` → false; else if `lastError.isSome` → true
  (covers elapsed backoff and legacy error caches); else existing TTL/rollback rules.
- `applyResult`: success resets `consecutiveFailures := 0`, `lastFailureMonoMs := none`,
  `lastError := none`; error records error, `lastFailureMonoMs := some nowMs`, and
  increments `consecutiveFailures`.
- `resolveFeed` body unchanged; `forceRefresh` still bypasses `needsRefresh`, hence
  bypasses active backoff. No proofs added.
