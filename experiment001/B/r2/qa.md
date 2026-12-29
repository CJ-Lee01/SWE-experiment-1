# QA

Checks run in cwd after implementation (raw output in `r2/checks.log`):
1. `lake build Weather.Cache` — passed, exit 0.
2. `lake env lean --run Test.lean` — passed, exit 0, "All Weather.Cache release-2 tests passed (6 groups)."

Coverage against `r2/contract.md`:
- R1/R7: compile-time use of `resolveFeed` at `Nat` and `String`; `FeedCaches`,
  timestamp helpers, and representative `Weather.Domain` checks pass; Domain unchanged.
- R2: fresh within TTL, boundary, TTL 0, and clock rollback.
- R3: successful refresh updates value/timestamp/mono time and clears error.
- R4: warm and cold failure preservation, `stale` vs `unavailable`, no invented timestamp.
- R5: immediate retry after recorded failure within TTL covers forced failure, cold
  failure, preserving failed retry, and clearing on success.
- R6: forced success bypasses TTL; forced failure preserves and reports stale.

Limitations: executable examples only, no formal proofs; no real clock/sleep, network,
persistence, concurrency, or thrown-IO-exception testing. `now` and `fetch` are injected.
