# Requirements — Release 4
- Suppress stale cached data when its age is at least 60000 ms: return a public
  state with `status = .unavailable` and `data = none`, while retaining the
  underlying `FeedCache` unchanged (including `lastGood`, `lastSuccessAt`,
  `lastSuccessMonoMs`, `lastError`, and backoff fields).
- Threshold is inclusive: age `>= 60000` ms suppresses; age `< 60000` ms keeps
  prior stale behavior (`status = .stale`, data preserved, error preserved).
- Suppression applies even while the failed cache is in its backoff window
  (when `resolveFeed` reuses the cache without fetching), as well as to a
  failed refresh result whose cached success is already 60000 ms old.
- Supersedes prior "stale always serves data" behavior only for stale data aged
  >= 60000 ms; fresh cache behavior and all other prior requirements remain.
- Preserve public `resolveFeed` signature and `Weather.Domain` unchanged.
- Write Lean theorem statements before implementation; proofs universal over
  actual cache functions; no sorry/axioms/unsafe; tests in `Test.lean`
  importing `Weather.Cache`.
- Record requirements, decisions, checks, limitations and logs in `r4/`;
  snapshot `Weather/Cache.lean` and `Test.lean` in `r4/` after checks.
