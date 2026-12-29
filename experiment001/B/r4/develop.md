# Development decisions (role: developer)

- Added `FeedCache.maxStaleAgeMs : Nat := 60000` as the inclusive stale-age cutoff.
- Added `FeedCache.toStateAt cache nowMs` alongside unchanged `toState`. It only
  transforms the legacy `stale` case (good value + recorded error + known success
  time) when `nowMs >= successMs` and `nowMs - successMs >= maxStaleAgeMs`, returning
  `unavailable` with `data := none` while preserving `lastSuccessAt` and `error`.
  All other states fall through to `toState` unchanged.
- `resolveFeed` now projects `entry.toStateAt nowMs` using its single clock
  observation, so suppression also applies to unchanged entries returned during active
  backoff and to forced failures. No fetch/backoff/TTL decisions changed.
- No proofs added; `Weather/Domain.lean` and public `resolveFeed` signature untouched.
- Tests: added `testStaleSuppression` (59999 boundary, 60000 inclusion, retained cache,
  backoff skip suppression, forced failure suppression, rollback, fresh old data,
  success recovery, legacy `toState`); prior 8 groups preserved.
