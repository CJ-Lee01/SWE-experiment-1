# Contract for `Weather.resolveShared`

## Purpose
`resolveShared` is a concurrent, single-feed entry point sharing one
`IO.Ref (FeedCache α)`. It preserves the caching, TTL, force-refresh, stale-age
suppression, and exponential-backoff policy of `resolveFeed`, while allowing
overlapping upstream fetches.

## Signature
`Weather.resolveShared (ref : IO.Ref (FeedCache α)) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedState α)`

## Behavioral contract
1. **Clock sampling:** Sample `now` once at request entry and use that value for
   refresh decisions, commit timestamps, and the returned state.
2. **Freshness decision:** Atomically inspect the shared cache using the same
   `needsRefresh` policy as `resolveFeed`: a non-forced request reuses the
   cache when `!cache.needsRefresh nowMs ttlMs`; otherwise it starts a fetch.
   `forceRefresh = true` always starts a fetch. No upstream call is made on a
   cache hit.
3. **Overlapping fetches:** Upstream `fetch` runs outside any cache lock, so
   multiple requests may fetch concurrently. Each starting fetch receives a
   monotonically increasing request sequence number/reservation.
4. **Commit ordering:** A fetch outcome (success or failure) commits only if
   its request sequence is greater than the last committed request sequence.
   Otherwise the outcome is discarded: an older request finishing late must
   never overwrite a newer committed result, including a newer failure being
   overwritten by an older success or vice versa.
5. **Atomic commit:** The comparison and cache update are one atomic reference
   operation. Accepted successes apply `FeedCache.applyResult` semantics
   (set value/timestamp/monotonic time, clear error/backoff); accepted failures
   record the error/failure time, increment `failureCount`, and leave the last
   good value/timestamp intact.
6. **Returned state:** The returned `FeedState α` is the committed cache state
   converted with `toStateAt nowMs` (including stale suppression at age
   `>= maxStaleAgeMs`). A rejected late completion returns the latest committed
   cache state observed at commit time, not its discarded outcome.
7. **Preserved APIs:** `FeedCache` policy helpers, `resolveFeed` signature and
   behavior, `FeedCaches`, and timestamp helpers remain compatible. Existing
   `resolveFeed` callers observe unchanged TTL, force, stale-age, and backoff
   behavior. No `sorry`, axioms, or `unsafe` code are introduced, and
   `Weather.Domain` and build configuration are unchanged.
