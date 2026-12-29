# Limitations
- `resolveFeed` IO fetch-call behavior is tested dynamically with `IO.Ref`, not proved as an IO-effect theorem; pure projection and guard lemmas prove the state-suppression and reuse conditions.
- Proofs are polymorphic over `α`; dynamic tests use `Nat`-valued caches.
- Suppression applies to stale cached data (a cache with `lastError = some _` and `lastGood = some _`); fresh data remains governed by TTL, even if its age exceeds 60000 ms. Age threshold is fixed at 60000 ms (no configuration).
- If stale data lacks `lastSuccessMonoMs`, age cannot be computed, so prior stale serving is retained.
- Suppressed unavailable state preserves `lastSuccessAt` and upstream `lastError`; no separate suppression reason string is introduced.
- Timestamps remain opaque strings; parsing/upstream validation out of scope.
- `FeedCache.toState` (time-unaware) is retained for compatibility and does not suppress; `resolveFeed` uses `toStateAt nowMs`.
