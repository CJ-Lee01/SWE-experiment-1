# Contracts

## Existing `resolveFeed` (unchanged)

`resolveFeed cache ttlMs forceRefresh now fetch timestampOf` samples `nowMs` once, serves a fresh
cache entry without fetching when `forceRefresh = false` and `FeedCache.needsRefresh` is false,
otherwise performs one fetch and applies its result with `FeedCache.applyResult`. It returns the
resulting cache and `toStateAt nowMs`. TTL expiry, force bypass, stale fallback, stale suppression
at age >= 60000 ms, clock regression, and the 1000→2000→4000→8000 ms failure backoff (inclusive
deadlines, reset on success) retain their existing behavior. Its signature is preserved.

## New `Weather.resolveShared`

```
Weather.resolveShared
  (ref : IO.Ref (FeedCache α))
  (ttlMs : Nat)
  (forceRefresh : Bool)
  (now : IO Nat)
  (fetch : IO (Except String α))
  (timestampOf : α → String) : IO (FeedState α)
```

- Samples `nowMs ← now` for this request.
- Atomically inspects the shared cache at request start. If `forceRefresh = false` and the cache
  does not need refresh, returns `cache.toStateAt nowMs` without calling `fetch`.
- Otherwise, atomically assigns this request a monotonically increasing request sequence number
  and releases the cache before calling `fetch`. Multiple requests may therefore overlap their
  fetches; no lock is held across `fetch`.
- After `fetch` completes, atomically commits the outcome using `applyResult cache nowMs result
  timestampOf` only if this request's sequence is greater than the sequence of the newest
  committed request. On commit, the cache records both the new sequence as newest committed and
  the outcome.
- An older request that completes after a newer request has committed is ignored: it must not
  overwrite the newer cache result (success or failure), its metadata, or its state. The late
  request returns `cache.toStateAt nowMs` from the current shared cache.
- A request committing successfully returns `committedCache.toStateAt nowMs` for its own commit;
  the shared ref always holds the committed cache.
- Existing TTL, forceRefresh, stale-age suppression, error/backoff metadata, and timestamps are
  exactly those produced by `needsRefresh` and `applyResult`; only commit ordering is added.
- The first request starts from the supplied cache's current data; request ordering metadata is
  internal bookkeeping and must not alter public feed fields or `resolveFeed` results.
