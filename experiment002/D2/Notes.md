# Notes — D2 `Weather.resolveShared`

## Response to Draft.md / Review.md

- Read `Draft.md`. `Review.md` does not exist in the working directory (verified
  by listing cwd and searching within cwd); no parent/sibling inspection done.
- Draft design is sound: extend `FeedCache` with defaulted `nextRequestId` and
  `committedRequestId`; preserve them in `applyResult`; issue tickets atomically
  under `IO.Ref`; perform `fetch` outside the atomic section so fetches overlap;
  commit through `commitIfNewer` using a fresh `now`; return the state of the
  newest committed cache.
- Revision to Draft theorem statements: the draft's
  `single_request_shared_matches_resolveFeed` is not provable as stated when a
  pre-existing committed ticket is at least `issueTicket c`. Add hypothesis
  `ticketIsNewer c (issueTicket c) = true`. Also add explicit plan/state
  equivalence statements tying `planShared` to `resolveFeed`'s condition and
  `toStateAt`. All other draft statements retained.

## Revised Lean theorem statements (recorded before coding)

```lean
theorem planShared_serve_iff {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : !forceRefresh && !c.needsRefresh nowMs ttlMs = true) :
    planShared c nowMs ttlMs forceRefresh = SharedPlan.serve c

theorem planShared_fetch_ticket {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : !forceRefresh && !c.needsRefresh nowMs ttlMs = false) :
    planShared c nowMs ttlMs forceRefresh =
      SharedPlan.fetch { c with nextRequestId := issueTicket c } (issueTicket c)

theorem planShared_matches_resolveFeed_decision {α : Type} (c : FeedCache α)
    (nowMs ttlMs : Nat) (forceRefresh : Bool) :
    (match planShared c nowMs ttlMs forceRefresh with
      | .serve _ => true
      | .fetch _ _ => false) =
    (!forceRefresh && !c.needsRefresh nowMs ttlMs)

theorem issueTicket_positive {α : Type} (c : FeedCache α) :
    0 < issueTicket c

theorem applyResult_preserves_bookkeeping {α : Type} (c : FeedCache α)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    (c.applyResult nowMs r timestampOf).nextRequestId = c.nextRequestId ∧
    (c.applyResult nowMs r timestampOf).committedRequestId
      = c.committedRequestId

theorem applyResult_success_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).lastGood = some value ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessAt =
      some (timestampOf value) ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessMonoMs = some nowMs ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastError = none ∧
    (c.applyResult nowMs (.ok value) timestampOf).failureCount = 0

theorem applyResult_error_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.applyResult nowMs (.error err) timestampOf).lastError = some err ∧
    (c.applyResult nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs ∧
    (c.applyResult nowMs (.error err) timestampOf).failureCount = c.failureCount + 1

theorem ticketIsNewer_iff {α : Type} (c : FeedCache α) (ticket : Nat) :
    ticketIsNewer c ticket = true ↔
      c.committedRequestId = none ∨
      ∃ committed, c.committedRequestId = some committed ∧ committed < ticket

theorem commitIfNewer_accepts {α : Type} (c : FeedCache α) (ticket nowMs : Nat)
    (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    (commitIfNewer c ticket nowMs r timestampOf).committedRequestId = some ticket

theorem commitIfNewer_rejects_unchanged {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = false) :
    commitIfNewer c ticket nowMs r timestampOf = c

theorem older_late_cannot_overwrite {α : Type} (c : FeedCache α)
    (committed ticket nowMs : Nat) (r : Except String α)
    (timestampOf : α → String)
    (hc : c.committedRequestId = some committed) (hle : ticket ≤ committed) :
    commitIfNewer c ticket nowMs r timestampOf = c

theorem commitIfNewer_newer_applies {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    feedFields (commitIfNewer c ticket nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf)

theorem committedRequestId_monotone {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    match c.committedRequestId, (commitIfNewer c ticket nowMs r timestampOf).committedRequestId with
    | none, _ => True
    | some old, none => False
    | some old, some next => old ≤ next

theorem single_request_shared_matches_resolveFeed {α : Type}
    (c : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c (issueTicket c) = true) :
    feedFields (commitIfNewer c (issueTicket c) nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf)

theorem backoffDelayMs_le_cap (n : Nat) : backoffDelayMs n ≤ 8000

theorem staleSuppressed_mono {α : Type} (c : FeedCache α) {t1 t2 : Nat}
    (hle : t1 ≤ t2) (h : staleSuppressed c t1 = true) :
    staleSuppressed c t2 = true

theorem needsRefresh_empty {α : Type} (ttlMs nowMs : Nat) :
    needsRefresh ({} : FeedCache α) nowMs ttlMs = true
```

## Decisions

- `applyResult` preserves ticket bookkeeping explicitly.
- `resolveShared`: atomic snapshot + ticket issue in a single `IO.Ref.modify`
  critical section (or compare-and-swap loop), then `fetch` outside the lock,
  then atomic commit gated by `commitIfNewer`; return `toStateAt` of the
  post-commit cache at the commit timestamp. Serve path returns `toStateAt` of
  the atomic snapshot at request timestamp.
- No `sorry`, `axioms`, `unsafe`; no changes to `Domain`, `lakefile.toml`.

## QA / Verification

- `lake build Weather.Cache`: passed (only deprecation/unused-variable linter
  warnings in theorem proof scripts; no errors).
- `lake env lean --run Test.lean`: passed, including all pre-existing tests plus
  shared-path TTL/force/stale/backoff tests and two deterministic overlap tests
  (newer success with late older success; newer failure with late older success).
- Verified no `sorry`, `axiom`, or `unsafe` in `Weather/Cache.lean`/`Test.lean`.
- `Weather/Domain.lean`, `lakefile.toml`, `lake-manifest.json`, `lean-toolchain`
  untouched.

## Limitations

- `Review.md` was not present in cwd; it could not be read.
- Atomicity of the snapshot/ticket and commit updates relies on Lean's
  `IO.Ref.modifyGet`; fetch execution is outside those update sections.
- Draft theorem hypotheses were parenthesized as
  `(!forceRefresh && !c.needsRefresh nowMs ttlMs) = true` because Lean parses
  unparenthesized `!x = true` as `!(x = true)`; this is a syntax clarification,
  not a semantic change.
