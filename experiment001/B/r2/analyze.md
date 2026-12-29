# Analysis

Inspected only cwd: `Weather/Cache.lean`, `Weather/Domain.lean`, `Test.lean`, and `r1/`.

Baseline (from release 1, carried into release 2):
- `FeedCache.needsRefresh` already returns `true` when `lastError.isSome`, so a recorded
  failure forces refresh even when `lastSuccessMonoMs` is within TTL.
- `applyResult` on `.error` updates only `lastError`, preserving last good value,
  `lastSuccessAt`, and `lastSuccessMonoMs`; on `.ok` it replaces all and clears error.
- `toState` yields `stale` for value+error, `fresh` for value without error, and
  `unavailable` for no value (with error retained).
- `resolveFeed` has the required public signature and honors `forceRefresh`.
- `Weather.Domain` is untouched.

Release-2 gap assessment:
- Production semantics already match R5 broadly, but executable coverage is incomplete
  for immediate retry after a cold failure and after a forced failure under a large TTL
  with a subsequent successful retry under non-forced resolve. Strengthen tests to make
  the release-2 guarantee explicit across ordinary, forced, and cold failures.
- No production change is required unless tests expose a defect. If one is found, make
  the smallest change in `Weather/Cache.lean` preserving R1 and R7.

Planned verification: `lake build Weather.Cache`, then
`lake env lean --run Test.lean`; snapshots in `r2/`.
