# Release 5 contracts (written before implementation changes)

Preserve all release-1 through release-4 requirements unless explicitly superseded.
`Weather/Domain.lean` and the public `resolveFeed` signature/behavior remain unchanged.

## New entry point
R5.1 Signature:
`Weather.resolveShared {α : Type} (ref : IO.Ref (FeedCache α)) (ttlMs : Nat)
(forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α))
(timestampOf : α → String) : IO (FeedState α)`.

R5.2 Each call samples `nowMs ← now` once. It reads the current cache from `ref`.
If `forceRefresh` is false and `needsRefresh nowMs ttlMs` is false, it performs no fetch
and no write, returning `cache.toStateAt nowMs`.

R5.3 Otherwise it invokes `fetch` without holding any lock, so overlapping calls may
run fetch concurrently. On completion it commits atomically through the ref.

R5.4 Attempt ordering and safety: an attempt is identified by its sampled `nowMs`
(its start watermark). The current cache's committed watermark is the maximum of its
`lastSuccessMonoMs` and `lastFailureMonoMs` (none if both absent).
- If the current cache is unchanged from the caller's pre-fetch snapshot, the result is
  applied with the existing `applyResult cache nowMs result timestampOf` semantics
  (covers sequential refreshes and clock rollback identically to `resolveFeed`).
- If the current cache changed concurrently, the attempt may commit only when
  `nowMs` is strictly greater than the current committed watermark; otherwise it is
  discarded and the current committed cache is kept unchanged. Thus an older completion
  can never overwrite a newer committed success or failure. If an older attempt commits
  first, a newer started attempt may still overwrite it.

R5.5 The returned `FeedState` is always `toStateAt` of the cache that is committed in
`ref` when the call returns, evaluated at the call's sampled `nowMs`. Discarded results
return the newer committed state, not the discarded fetch result.

R5.6 Prior semantics remain: success resets error/backoff and records timestamp+value;
failure preserves last good/times and increments failure metadata; stale-age cutoff at
60000 ms applies through `toStateAt`; `resolveFeed` signature and results are unchanged.

Limitations (prose, not formal): ordering uses the monotonic `now` supplied by callers;
attempts sharing exactly the same start timestamp concurrently are ordered only by the
unchanged-snapshot rule and otherwise treated conservatively; no formal proofs.
