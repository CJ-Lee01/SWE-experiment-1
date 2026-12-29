# Draft: `Weather.resolveShared` specification

Scope: specification only. No implementation is proposed in this file.

## Required interface

```lean
def resolveShared {α : Type}
    (ref : IO.Ref (FeedCache α)) (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α)
```

The existing `resolveFeed` signature and observable behavior remain unchanged:
TTL expiry, `forceRefresh`, stale fallback, 60 000 ms stale suppression, and
failure backoff (`1000, 2000, 4000, 8000`, inclusive deadlines). Existing pure
helpers keep their current semantics.

## Planned design

1. Extend `FeedCache α` with two defaulted bookkeeping fields, invisible to
   `FeedState` and existing construction:
   - `nextRequestId : Nat := 0`
   - `committedRequestId : Option Nat := none`
2. `applyResult` retains its current effect on feed fields (`lastGood`,
   timestamps, error, failure count) and preserves the two bookkeeping fields.
3. A refresh decision and ticket issuance happen atomically through one
   `IO.Ref` update: either serve the current snapshot without fetching, or
   mint `ticket = cache.nextRequestId + 1`, store the incremented counter, and
   record the snapshot/ticket for this request.
4. The `fetch` action runs outside the atomic section, so fetches may overlap.
   On completion, read `commitNow ← now`, then atomically apply
   `commitIfNewer ticket commitNow result timestampOf`. Commit only when the
   current `committedRequestId` is absent or strictly smaller than `ticket`.
   A rejected late request leaves the reference untouched.
5. Return `toStateAt committedCache commitNow`, including when the request was
   rejected: this exposes the newest committed result and its stale/backoff
   state without overwriting it.
6. A no-fetch path returns `toStateAt snapshot requestNow` from its single
   atomic snapshot read.

## Proposed pure helpers

```lean
namespace Weather

/-- Monotone ticket for one refresh attempt. -/
def issueTicket {α : Type} (c : FeedCache α) : Nat :=
  c.nextRequestId + 1

/-- A ticket may commit only if it is strictly newer than the last commit. -/
def ticketIsNewer {α : Type} (c : FeedCache α) (ticket : Nat) : Bool :=
  match c.committedRequestId with
  | none => true
  | some committed => committed < ticket

/-- Pure commit gate. A rejected commit returns the cache exactly unchanged. -/
def commitIfNewer {α : Type} (c : FeedCache α) (ticket : Nat)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    : FeedCache α :=
  if ticketIsNewer c ticket then
    let updated := c.applyResult nowMs result timestampOf
    { updated with committedRequestId := some ticket }
  else
    c

/-- Shared refresh decision from one atomic snapshot. -/
inductive SharedPlan (α : Type) where
  | serve (cache : FeedCache α)
  | fetch (cacheWithIssuedTicket : FeedCache α) (ticket : Nat)

def planShared {α : Type} (c : FeedCache α) (nowMs : Nat)
    (ttlMs : Nat) (forceRefresh : Bool) : SharedPlan α :=
  if !forceRefresh && !c.needsRefresh nowMs ttlMs then
    .serve c
  else
    let ticket := issueTicket c
    .fetch { c with nextRequestId := ticket } ticket

/-- Projection onto fields observable by existing `resolveFeed` behavior. -/
def feedFields {α : Type} (c : FeedCache α) : FeedCache α :=
  { lastGood := c.lastGood
    lastSuccessAt := c.lastSuccessAt
    lastSuccessMonoMs := c.lastSuccessMonoMs
    lastError := c.lastError
    lastFailureMonoMs := c.lastFailureMonoMs
    failureCount := c.failureCount }

end Weather
```

`applyResult` is specified to preserve `nextRequestId` and
`committedRequestId`; `commitIfNewer` then sets `committedRequestId`.

## Lean theorem statements

```lean
namespace Weather

theorem planShared_serve_iff {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : !forceRefresh && !c.needsRefresh nowMs ttlMs = true) :
    planShared c nowMs ttlMs forceRefresh = SharedPlan.serve c
  := by sorry

theorem planShared_fetch_ticket {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : !forceRefresh && !c.needsRefresh nowMs ttlMs = false) :
    planShared c nowMs ttlMs forceRefresh =
      SharedPlan.fetch { c with nextRequestId := issueTicket c } (issueTicket c)
  := by sorry

theorem issueTicket_positive {α : Type} (c : FeedCache α) :
    0 < issueTicket c
  := by sorry

theorem applyResult_preserves_bookkeeping {α : Type} (c : FeedCache α)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    (c.applyResult nowMs r timestampOf).nextRequestId = c.nextRequestId ∧
    (c.applyResult nowMs r timestampOf).committedRequestId
      = c.committedRequestId
  := by sorry

theorem applyResult_success_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).lastGood = some value ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessAt =
      some (timestampOf value) ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessMonoMs = some nowMs ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastError = none ∧
    (c.applyResult nowMs (.ok value) timestampOf).failureCount = 0
  := by sorry

theorem applyResult_error_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.applyResult nowMs (.error err) timestampOf).lastError = some err ∧
    (c.applyResult nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs ∧
    (c.applyResult nowMs (.error err) timestampOf).failureCount = c.failureCount + 1
  := by sorry

theorem ticketIsNewer_iff {α : Type} (c : FeedCache α) (ticket : Nat) :
    ticketIsNewer c ticket = true ↔
      c.committedRequestId = none ∨
      ∃ committed, c.committedRequestId = some committed ∧ committed < ticket
  := by sorry

theorem commitIfNewer_accepts {α : Type} (c : FeedCache α) (ticket nowMs : Nat)
    (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    (commitIfNewer c ticket nowMs r timestampOf).committedRequestId = some ticket
  := by sorry

theorem commitIfNewer_rejects_unchanged {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = false) :
    commitIfNewer c ticket nowMs r timestampOf = c
  := by sorry

/-- Main race guarantee: a request no newer than the committed ticket cannot
change any field of the shared cache, even if it finishes late. -/
theorem older_late_cannot_overwrite {α : Type} (c : FeedCache α)
    (committed ticket nowMs : Nat) (r : Except String α)
    (timestampOf : α → String)
    (hc : c.committedRequestId = some committed) (hle : ticket ≤ committed) :
    commitIfNewer c ticket nowMs r timestampOf = c
  := by sorry

theorem commitIfNewer_newer_applies {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    feedFields (commitIfNewer c ticket nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf)
  := by sorry

theorem committedRequestId_monotone {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    match c.committedRequestId, (commitIfNewer c ticket nowMs r timestampOf).committedRequestId with
    | none, _ => True
    | some old, none => False
    | some old, some next => old ≤ next
  := by sorry

/-- In a quiescent single-request execution the shared path has exactly the
old feed behavior. -/
theorem single_request_shared_matches_resolveFeed {α : Type}
    (c : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    feedFields (commitIfNewer c (issueTicket c) nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf)
  := by sorry

end Weather
```

`needsRefresh`, `staleSuppressed`, `toStateAt`, `toState`, `backoffDelayMs`,
and `maxStaleAgeMs` are retained with unchanged definitions; the implementation
must also prove `planShared`'s decision condition and returned state are
syntactically the same calls as `resolveFeed`'s TTL/force/stale/backoff logic.
