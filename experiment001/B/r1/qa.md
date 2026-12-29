# QA

Checks executed in cwd (exit statuses and output in `r1/checks.log`):
1. `lake build Weather.Cache` — passed.
2. `lake env lean --run Test.lean` — passed, 6 test groups, exit 0.

Coverage of contracts:
- R1/R7: compile-time use of `resolveFeed` with `Nat` and `String` feeds; `FeedCaches`
  defaults, timestamp helpers and representative `Domain` parsing/lookup checks pass.
- R2: fresh within TTL, exact TTL boundary, TTL 0, clock rollback.
- R3: successful refresh updates value/timestamp/mono time and clears error.
- R4: failed warm refresh preserves value and both timestamps, yields `stale`;
  failed cold refresh yields `unavailable` with no fabricated success timestamp.
- R5: recorded error triggers retry on next ordinary request despite TTL; failed retry
  stays stale, later success clears error.
- R6: forced success bypasses TTL; forced failure preserves and returns stale.

Limitations: no formal proof; no wall-clock/sleep/timing test, network, persistence or
concurrency testing. `now` is injected as `IO Nat` in tests.
