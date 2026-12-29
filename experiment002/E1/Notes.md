# Notes — E1 concurrent resolveShared

## Review response (read Draft.md and Review.md before coding)

Accepted Review findings:
1. **Atomicity**: ticket reservation and commit compare-and-write will each be one `IO.Ref.modifyGet` closure on the same ref. Commit checks `ticket > current.committedTicket`, applies `current.applyResult ...`, sets `committedTicket := ticket`, preserves `nextTicket`, and returns `updated.toStateAt nowMs` from that same closure (linearization point). No read/write split, no lock across `fetch`.
2. **Commit base**: commit applies to the atomically reread `current` cache, not the fetch-start `cache0`. Thus an older success committed first is preserved when a newer failure commits later, matching sequential `resolveFeed` state handling.
3. **applyResult ticket reset**: `.ok` branch changes to `{ cache with ... }` so both ordering fields are preserved by `applyResult` and hence `resolveFeed`. Added preservation lemmas.
4. **False/vacuous draft theorems revised**:
   - `fresh_without_force_serves_cache`: restricted with `lastError = none` (TTL freshness and stale suppression are independent; Review §5 counterexample).
   - `backoff_unmet_blocks_refresh`: corrected to `failMs ≤ nowMs` and `nowMs - failMs < backoffDelayMs`; separate clock-regression refresh lemma.
   - `shared_commit_order_independent`: replaced field-equality claim with max-ticket invariant for both commit orders; late-lower rejection separately.
   - `resolveFeed_matches_reference`: replaced vacuous reference equality with lemmas about actual `needsRefresh`, `applyResult` ticket preservation, and non-fetch branch behavior.
   - `reserveTicket_unique`: documented as pure single-state property; thread uniqueness comes from atomic `modifyGet` reservation, not the pure lemma.
5. **Semantics choice**: newest *completed atomic commit* wins; a newer failure may legitimately erase only failure-transition fields on the current cache and keeps committed `lastGood`. A newer committed failure causes an older uncommitted success to be discarded (intended ticket policy).
6. **Pre-fetch fresh path**: returns snapshot `cache0.toStateAt nowMs` without fetch; may race with an in-flight fetch, documented linearization choice.

## Revised theorem obligations (actual helpers in Weather/Cache.lean)

- `commitResult_rejects_older`, `commitResult_accepts_newer`
- `commitResult_committedTicket_monotone`, `commitResult_nextTicket_never_lowers`
- `rejected_commit_preserves_feed_fields` (including `nextTicket`)
- `applyResult_preserves_tickets` (both `.ok` and `.error`)
- `reserveTicket_monotone`, `reserveTicket_unique` (pure state facts)
- `stale_suppressed_iff`, `stale_suppression_hides_data_keeps_cache`
- `force_refresh_always_uses_fetch_result`
- `fresh_without_force_serves_cache` (with `lastError = none`)
- `backoff_unmet_blocks_refresh` (corrected), `clock_regression_forces_refresh`, `backoff_reached_allows_refresh`
- `shared_late_older_cannot_overwrite`, `shared_commit_max_ticket_order_independent`
- `needsRefresh_error_some`, `needsRefresh_ok_fresh` decision helper lemmas

## Decisions / limits

- Public signatures: `resolveFeed` unchanged; `resolveShared` added exactly as requested.
- `FeedCache` gains `nextTicket`/`committedTicket` defaults; old fields/defaults unchanged; `toStateAt` unchanged.
- Limit: Lean pure proofs establish atomic-closure helper invariants; IO scheduling/atomicity relies on `IO.Ref.modifyGet` and is exercised by overlap tests (not a formal IO history logic).
- No external agents, no repository parent/sibling inspection, no Domain or build file edits, no sorry/axiom/unsafe.

## QA record

- `lake build Weather.Cache` — passed (all universal Lean theorems in `Weather.Cache` proved, no sorry/axiom/unsafe).
- `lake env lean --run Test.lean` — passed; existing sequential tests and new overlap tests all PASS, ending `ALL TESTS PASSED`.
- New overlap tests covered: late older success rejected after newer success; older success then newer failure retains `lastGood`; newer failure first discards older late success; rejected late older failure leaves success/backoff fields intact; TTL reuse/force refresh; `resolveFeed` preserves ticket metadata.
- Proofs cover pure atomic-closure helpers; actual concurrency relies on `IO.Ref.modifyGet` atomicity and is behaviorally tested, not formally modeled as an IO history logic.
- Files changed: `Weather/Cache.lean`, `Test.lean`, `Notes.md`. `Weather/Domain.lean`, `lakefile.toml`, `lean-toolchain`, `Draft.md`, `Review.md` untouched.
