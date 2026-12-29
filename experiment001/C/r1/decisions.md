# Decisions and role notes
- Analyst: reviewed `Weather/Domain.lean` and `Weather/Cache.lean`. Existing cache predicates and update semantics already matched release 1; public `resolveFeed` and `Domain` left untouched.
- Developer: wrote theorem statements first in `r1/theorems.md`, then appended machine-checked proofs to `Weather/Cache.lean` and added `Test.lean`.
- QA: ran `lake build Weather.Cache` and `lake env lean --run Test.lean`; both passed. Checked no `sorry`, `axiom`, or `unsafe` in source/test files.
- Reviewer: confirmed failed `applyResult` preserves `lastGood`, `lastSuccessAt`, `lastSuccessMonoMs`; `toState` yields stale with good data and unavailable without it; fresh cache skips fetch; TTL boundary, clock rollback, forceRefresh, and revival on success are covered.
