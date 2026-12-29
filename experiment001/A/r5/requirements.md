# Release 5 requirements
- Add concurrent shared-cache entry point `Weather.resolveShared` with signature:
  `{α : Type} (ref : IO.Ref (FeedCache α)) (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α)) (timestampOf : α → String) : IO (FeedState α)`.
- Overlapping upstream fetches are allowed (no single-flight serialization required).
- An older completion must never overwrite a newer committed result, including success-over-newer-success and success-over-newer-failure.
- Preserve public `resolveFeed` signature, `Weather/Domain.lean`, and all prior release 1-4 cache/TTL/backoff/stale/force/clock/age-suppression requirements.
- Executable tests live in `Test.lean` importing `Weather.Cache`; no formal proofs.
- Record requirements, decisions, checks, limitations and logs in `r5/`, snapshot `Weather/Cache.lean` and `Test.lean` there after checks.
