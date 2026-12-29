# Notes: resolveShared revision

## Review response (recorded before coding)

- F1 accepted: `applyResult` `.ok` now uses `{ cache with ... }` so `nextRequestId`
  and `committedRequestId` are preserved on success; failure branch already did.
- F2 accepted: sample `requestNow ← now` once at entry (before the atomic plan)
  and reuse it for planning, commit timestamp, and returned `toStateAt`, matching
  `resolveFeed`. No second `now` call and no timing shift. Trade-off: a request
  finishing late reports state at its own start time, not wall-clock completion;
  documented as the single-timestamp contract.
- F3 accepted: added `WellFormed c := committedRequestId = none ∨ ... k ≤ nextRequestId`
  as a Prop, proved `planShared` fetch increases `nextRequestId` to the issued
  ticket and preserves well-formedness, proved `applyResult` and gated commits
  preserve it, and added `WellFormed c` as a premise to
  `single_request_shared_matches_resolveFeed`.
- F4 accepted: both planning and commit use one atomic `IO.Ref.modifyGet`; no
  `now` or `fetch` runs inside either atomic section. Commit gate reads the
  current ref value at completion time, not the planning snapshot.
- F5 accepted and documented: overlapping failure counts are completion-order
  dependent. The numeric gate blocks an older ticket after a newer commit, but an
  older ticket committing before the newer one finishes can apply one failure
  increment before the newer ticket applies another. "Newest committed by ticket
  wins", not "latest success wins".
- F6 noted: `FeedCache` gains two defaulted fields, changing `Repr` output;
  existing `{}` construction and field access still compile.
- F7 accepted: added `feedFields` projection, `toStateAt` equality from equal
  feed fields, and serve-path equivalence theorem.

## Revised theorem obligations

Keep all Draft helpers plus: `planShared_serve_iff`, `planShared_fetch_ticket`,
`issueTicket_positive`, `applyResult_preserves_bookkeeping`,
`applyResult_success_fields`, `applyResult_error_fields`, `ticketIsNewer_iff`,
`commitIfNewer_accepts`, `commitIfNewer_rejects_unchanged`,
`older_late_cannot_overwrite`, `commitIfNewer_newer_applies`,
`committedRequestId_monotone`, `single_request_shared_matches_resolveFeed`
(with `WellFormed c`), `applyResult_wellFormed`, `planShared_preserves_wellFormed`,
`commitIfNewer_preserves_wellFormed`, `toStateAt_congr_feedFields`,
`shared_serve_matches_resolveFeed`. No `sorry`, `axiom`, `unsafe`, Domain or
build edits.

## QA / decisions / limits

(filled after build and tests)

- QA: `lake build Weather.Cache` succeeded; `lake env lean --run Test.lean`
  exited 0 with 145 PASS lines and `ALL TESTS PASSED`, including 16 new
  overlap/regression checks. Grep confirmed no `sorry`, `axiom`, or `unsafe`
  in `Weather/Cache.lean` or `Test.lean`. Domain and build files untouched.
- Decisions: single `requestNow` reused for plan/commit/return; atomic
  `ST.Ref.modifyGet` via `IO.Ref` for plan and commit, `fetch` outside both;
  older ticket rejected after newer commit; returned state is projected from
  the cache snapshot at commit (or serve snapshot) at `requestNow`.
- Limits: `WellFormed` is a precondition for single-request equivalence;
  `resolveShared` assumes stored caches start well-formed and follow its
  transitions. Overlapping failures can count twice depending on completion
  order (tested/documented), and a late older request reports state at its own
  start timestamp rather than completion wall-clock time.
