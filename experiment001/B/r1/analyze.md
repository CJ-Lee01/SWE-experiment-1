# Analysis

Inspected cwd only: `lakefile.toml`, `Weather/Domain.lean`, `Weather/Cache.lean`.

Baseline state:
- `FeedCache.applyResult` on error uses `{ cache with lastError := some err }`, so last
  good data, last success timestamp and monotonic time are already preserved.
- `toState` maps preserved data plus error to `stale`, and no data to `unavailable`.
- `resolveFeed` matches the required public signature and forces refresh on request.
- Gap found against the documented retry intent in `Cache.lean` and R5: after a failed
  forced refresh within TTL, `needsRefresh` only checked TTL, so a subsequent ordinary
  request would serve `stale` without retrying upstream. Fix: a recorded `lastError`
  also makes `needsRefresh` true.
- TTL boundary (`>= ttlMs`), TTL 0, and clock rollback (`nowMs < successMs`) already
  force refresh.
- Domain is untouched.

Planned verification: `lake build Weather.Cache`, then `lake env lean --run Test.lean`.
