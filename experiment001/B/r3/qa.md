# QA record (role: QA)

Checks run from repository root (see `checks.log`):
- `lake build Weather.Cache` — exit 0, build completed successfully.
- `lake env lean --run Test.lean` — exit 0, "All Weather.Cache release-3 tests passed (8 groups)."

Coverage against `contract.md`:
- R1/R7: signature and polymorphic `resolveFeed` test, default `FeedCaches`, Domain parsing/lookup helpers.
- R2: TTL fresh/boundary/0/rollback tests.
- R3: success updates, clears error, resets `consecutiveFailures`/`lastFailureMonoMs`.
- R4: failed refresh preserves data/times; stale/unavailable states.
- R5: delay schedule 1000/2000/4000/8000/8000; inclusive deadline at each step;
  waiting skips fetch and returns stale/unavailable unchanged; cold-cache backoff;
  forced failure bypasses and advances backoff; forced success resets; post-reset failure 1000ms.
- R6: forced fetch bypasses TTL and active backoff.
- R8: `needsRefresh` assertions for active backoff, deadlines, legacy error-without-metadata.

Limitations: no formal proofs, no real clock/network/concurrency; only typed `Except String`
failures and single-observation monotonic time are exercised.
