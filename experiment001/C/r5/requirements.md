# Requirements — Release 5
- Add `Weather.resolveShared`:
  `{α : Type} → (ref : IO.Ref (FeedCache α)) → (ttlMs : Nat) → (forceRefresh : Bool) → (now : IO Nat) → (fetch : IO (Except String α)) → (timestampOf : α → String) → IO (FeedState α)`.
- Single-feed concurrent entry point operating on a shared cache ref; preserve all
  prior freshness, TTL, force-refresh, backoff, stale-serving and stale-suppression
  semantics implemented by `needsRefresh`, `applyResult`, `toStateAt`.
- Overlapping fetches are allowed (no lock held across `fetch`; concurrent callers
  may both fetch).
- An older completion (smaller monotonic observation `now`) must never overwrite
  a newer committed result; rejected completions leave the shared cache untouched.
- Preserve public `resolveFeed` signature and behavior and `Weather.Domain` unchanged.
- Write Lean theorem statements before implementation; prove universal properties
  about actual cache/commit functions; no sorry/axioms/unsafe.
- Tests in `Test.lean` importing `Weather.Cache`; proofs in `Weather/Cache.lean`.
- Run `lake build Weather.Cache` and `lake env lean --run Test.lean`; record
  requirements, decisions, checks, limitations, logs, and snapshots in `r5/`.
