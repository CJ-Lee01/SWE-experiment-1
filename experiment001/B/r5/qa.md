# Release 5 QA (role: QA)

Checks from repository root:
- `lake build Weather.Cache` — exit 0.
- `lake env lean --run Test.lean` — exit 0, all 12 test groups passed, including all
  9 prior release-4 groups and 3 new release-5 groups.

Coverage against `contract.md`:
- R5.1/R5.2: polymorphic shared ref; fresh hit skips fetch and does not mutate ref;
  returned state matches `toStateAt`.
- R5.3/R5.4: real overlapping fetches via `IO.asTask` + `IO.Promise` gates: older
  success blocked in flight, newer success commits first, older completion is
  discarded and ref retains newer; older failure likewise discarded; older-first then
  newer-started commit overwrites correctly.
- R5.5: discarded caller receives newer committed `FeedState`; success and stale
  states project correctly.
- R5.6: shared success/failure semantics, backoff skip, force refresh, stale-age
  cutoff at 60000 ms, rollback behavior when snapshot unchanged; prior `resolveFeed`
  and compatibility tests still pass.

Limitations: executable example tests only; no formal proofs; concurrency tests use
supplied pure `now` values and promise gates, not a real clock or network; attempts
with exactly equal start timestamps are only tested indirectly by conservative rule.
