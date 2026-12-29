# Release 5 development (role: develop)

Contracts were written in `contract.md` before editing code.

Changes in `Weather/Cache.lean`:
- Added `FeedCache.latestOutcomeMonoMs` helper (maximum of success/failure monotonic
  timestamps).
- Added `resolveShared` using `ref.get` for the non-refresh fast path, running `fetch`
  unlocked, then `ref.modifyGet` for an atomic commit decision. Commit checks snapshot
  equality (all prior cache fields) to preserve sequential/rollback behavior; if the
  cache changed, it requires the attempt's start time strictly greater than the current
  watermark, otherwise discards.
- Returned state is `toStateAt` of the committed/current cache at the sampled time.
- `resolveFeed`, `applyResult`, `toStateAt`, `FeedCaches`, and `Domain.lean` untouched.

Tests added to `Test.lean` import only `Weather.Cache`, covering shared fast path,
success/failure commit, stale suppression, force refresh, discarded older concurrent
completion (success and failure), newer-after-older, and overlapping fetch execution.
