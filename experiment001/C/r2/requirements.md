# Requirements — Release 2
- Retry immediately after ANY failed refresh, even while the cached success is still within its TTL.
- Supersedes prior freshness behavior: a cache with `lastError = some _` always requires refresh.
- Preserve all prior requirements: failure preserves lastGood/lastSuccessAt/lastSuccessMonoMs and records lastError; toState yields stale with data or unavailable without it; missing data/time, clock rollback, TTL expiry trigger refresh; success clears error and refreshes freshness.
- Preserve public `resolveFeed` signature and `Weather.Domain` unchanged.
- Theorem statements written before implementation; proofs universal over actual cache functions; no sorry/axioms/unsafe; tests in Test.lean.
