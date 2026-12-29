# Release 5 analysis (role: analyze)

Scope: extend `Weather/Cache.lean` with a concurrent single-feed cache entry point
`Weather.resolveShared`; preserve `resolveFeed`, `Weather/Domain.lean`, and all prior
cache semantics. Tests live in `Test.lean` importing `Weather.Cache`; no formal proofs.

Key observations:
- `IO.Ref.modifyGet` is the primitive for an atomic read-modify-write commit decision.
- `FeedCache` already stores `lastSuccessMonoMs` and `lastFailureMonoMs`, which identify
  the most recent committed outcome; the maximum of the two is the committed watermark.
- Overlapping fetches require that no lock is held while `fetch` runs: each caller reads
  the ref, decides from that snapshot, releases control for `fetch`, then commits through
  an atomic `modifyGet` that checks the in-flight attempt's start timestamp against the
  current committed watermark.
- Failures and successes both advance the watermark; a stale older completion is
  discarded without touching the ref or its error/backoff metadata.
- Returned `FeedState` uses `toStateAt` with the invocation's sampled time, preserving
  release-4 stale-age suppression.
