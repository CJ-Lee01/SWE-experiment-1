import Weather.Domain

namespace Weather

/-- Cached state for one feed. `lastSuccessMonoMs` records when the last
successful fetch happened; failed refreshes leave it unchanged. Failure
backoff state tracks when the most recent failed attempt happened and how
many consecutive failures have occurred. -/
structure FeedCache (α : Type) where
  lastGood : Option α := none
  lastSuccessAt : Option String := none
  lastSuccessMonoMs : Option Nat := none
  lastError : Option String := none
  lastFailureMonoMs : Option Nat := none
  failureCount : Nat := 0
  nextRequestId : Nat := 0
  committedRequestId : Option Nat := none
  deriving Repr

namespace FeedCache

/-- Delay before retrying after the given number of consecutive failures:
1000ms doubling up to a cap of 8000ms. -/
def backoffDelayMs (failureCount : Nat) : Nat :=
  match failureCount with
  | 0 => 0
  | 1 => 1000
  | 2 => 2000
  | 3 => 4000
  | _ => 8000

/-- Maximum age of cached data that may still be served as stale fallback.
At or beyond this age (inclusive), stale data is suppressed from the public
feed state while the cache itself is retained. -/
def maxStaleAgeMs : Nat := 60000

/-- True when a stale cached value is too old to be exposed. -/
def staleSuppressed {α : Type} (cache : FeedCache α) (nowMs : Nat) : Bool :=
  match cache.lastGood, cache.lastError, cache.lastSuccessMonoMs with
  | some _, some _, some successMs => nowMs >= successMs && nowMs - successMs >= maxStaleAgeMs
  | _, _, _ => false

/-- True when this feed needs an upstream fetch: it has no usable cached
value, its TTL has expired, or its most recent refresh failed and the
exponential backoff deadline has been reached (inclusive). -/
def needsRefresh {α : Type} (cache : FeedCache α) (nowMs : Nat) (ttlMs : Nat) : Bool :=
  match cache.lastError with
  | some _ =>
      match cache.lastFailureMonoMs with
      | some failMs =>
          nowMs < failMs || nowMs - failMs >= backoffDelayMs cache.failureCount
      | none => true
  | none =>
      match cache.lastGood, cache.lastSuccessMonoMs with
      | none, _ => true
      | some _, none => true
      | some _, some successMs =>
          nowMs < successMs || nowMs - successMs >= ttlMs

/-- Convert cached state into the public feed state. -/
def toState {α : Type} (cache : FeedCache α) : FeedState α :=
  match cache.lastGood with
  | some value =>
      let status := if cache.lastError.isSome then .stale else .fresh
      { status, data := some value, lastSuccessAt := cache.lastSuccessAt, error := cache.lastError }
  | none =>
      { status := .unavailable
        data := none
        lastSuccessAt := cache.lastSuccessAt
        error := cache.lastError
      }

/-- Convert cached state into the public feed state at `nowMs`, suppressing
stale fallback data at age >= 60000ms. Suppression affects only the returned
state; the cache retains its value and failure metadata for later recovery. -/
def toStateAt {α : Type} (cache : FeedCache α) (nowMs : Nat) : FeedState α :=
  if cache.staleSuppressed nowMs then
    { status := .unavailable
      data := none
      lastSuccessAt := cache.lastSuccessAt
      error := cache.lastError }
  else
    cache.toState

/-- Apply one fetch outcome at the given monotonic timestamp. -/
def applyResult {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) : FeedCache α :=
  match result with
  | .ok value =>
      { lastGood := some value
        lastSuccessAt := some (timestampOf value)
        lastSuccessMonoMs := some nowMs
        lastError := none
        lastFailureMonoMs := none
        failureCount := 0
        nextRequestId := cache.nextRequestId
        committedRequestId := cache.committedRequestId
      }
  | .error err =>
      { cache with
          lastError := some err
          lastFailureMonoMs := some nowMs
          failureCount := cache.failureCount + 1 }

end FeedCache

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

/-- Resolve one feed for a request: reuse cache when fresh, otherwise refresh.
`forceRefresh` bypasses the TTL but still falls back to stale data on failure. -/
def resolveFeed {α : Type} (cache : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat) (fetch : IO (Except String α)) (timestampOf : α → String)
    : IO (FeedCache α × FeedState α) := do
  let nowMs ← now
  let entry ←
    if !forceRefresh && !cache.needsRefresh nowMs ttlMs then
      pure cache
    else
      let result ← fetch
      pure (cache.applyResult nowMs result timestampOf)
  pure (entry, entry.toStateAt nowMs)

/-- Resolve one feed through a shared reference. The decision and ticket issuance
are a single atomic `IO.Ref` update; the fetch runs outside that update so
requests may overlap. Commits are gated by monotone tickets so a late older
request never overwrites a newer committed result. -/
def resolveShared {α : Type}
    (ref : IO.Ref (FeedCache α)) (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let plan ← ref.modifyGet fun c =>
    match planShared c nowMs ttlMs forceRefresh with
    | .serve snapshot => (SharedPlan.serve snapshot, c)
    | .fetch cWithTicket ticket => (SharedPlan.fetch cWithTicket ticket, cWithTicket)
  match plan with
  | .serve snapshot => pure (snapshot.toStateAt nowMs)
  | .fetch _ ticket =>
      let result ← fetch
      let commitNow ← now
      let committed ← ref.modifyGet fun c =>
        let next := commitIfNewer c ticket commitNow result timestampOf
        (next, next)
      pure (committed.toStateAt commitNow)

/-- Caches for all feeds held by the server. -/
structure FeedCaches where
  nowcast : FeedCache Nowcast := {}
  dayForecast : FeedCache DayForecast := {}
  psi : FeedCache AirQualityFeed := {}
  pm25 : FeedCache AirQualityFeed := {}
  deriving Repr

def nowcastTimestamp (n : Nowcast) : String := n.updatedTimestamp

def dayForecastTimestamp (d : DayForecast) : String := d.updatedTimestamp

def psiTimestamp (f : AirQualityFeed) : String := f.updatedTimestamp

def pm25Timestamp (f : AirQualityFeed) : String := f.updatedTimestamp

theorem planShared_serve_iff {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : (!forceRefresh && !c.needsRefresh nowMs ttlMs) = true) :
    planShared c nowMs ttlMs forceRefresh = SharedPlan.serve c := by
  unfold planShared
  rw [if_pos h]

theorem planShared_fetch_ticket {α : Type} (c : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool)
    (h : (!forceRefresh && !c.needsRefresh nowMs ttlMs) = false) :
    planShared c nowMs ttlMs forceRefresh =
      SharedPlan.fetch { c with nextRequestId := issueTicket c } (issueTicket c) := by
  unfold planShared
  rw [if_neg (by simp [h])]

theorem planShared_matches_resolveFeed_decision {α : Type} (c : FeedCache α)
    (nowMs ttlMs : Nat) (forceRefresh : Bool) :
    (match planShared c nowMs ttlMs forceRefresh with
      | .serve _ => true
      | .fetch _ _ => false) =
    (!forceRefresh && !c.needsRefresh nowMs ttlMs) := by
  unfold planShared
  by_cases h : (!forceRefresh && !c.needsRefresh nowMs ttlMs) = true
  · rw [if_pos h]
    simp [h]
  · rw [if_neg h]
    simp [h]

theorem issueTicket_positive {α : Type} (c : FeedCache α) :
    0 < issueTicket c := by
  simp [issueTicket]

theorem applyResult_preserves_bookkeeping {α : Type} (c : FeedCache α)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    (c.applyResult nowMs r timestampOf).nextRequestId = c.nextRequestId ∧
    (c.applyResult nowMs r timestampOf).committedRequestId
      = c.committedRequestId := by
  cases r <;> simp [FeedCache.applyResult]

theorem applyResult_success_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).lastGood = some value ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessAt =
      some (timestampOf value) ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessMonoMs = some nowMs ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastError = none ∧
    (c.applyResult nowMs (.ok value) timestampOf).failureCount = 0 := by
  simp [FeedCache.applyResult]

theorem applyResult_error_fields {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.applyResult nowMs (.error err) timestampOf).lastError = some err ∧
    (c.applyResult nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs ∧
    (c.applyResult nowMs (.error err) timestampOf).failureCount = c.failureCount + 1 := by
  simp [FeedCache.applyResult]

theorem ticketIsNewer_iff {α : Type} (c : FeedCache α) (ticket : Nat) :
    ticketIsNewer c ticket = true ↔
      c.committedRequestId = none ∨
      ∃ committed, c.committedRequestId = some committed ∧ committed < ticket := by
  unfold ticketIsNewer
  cases h : c.committedRequestId with
  | none => simp [h]
  | some committed => simp [h]

theorem commitIfNewer_accepts {α : Type} (c : FeedCache α) (ticket nowMs : Nat)
    (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    (commitIfNewer c ticket nowMs r timestampOf).committedRequestId = some ticket := by
  simp [commitIfNewer, h]

theorem commitIfNewer_rejects_unchanged {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = false) :
    commitIfNewer c ticket nowMs r timestampOf = c := by
  simp [commitIfNewer, h]

theorem older_late_cannot_overwrite {α : Type} (c : FeedCache α)
    (committed ticket nowMs : Nat) (r : Except String α)
    (timestampOf : α → String)
    (hc : c.committedRequestId = some committed) (hle : ticket ≤ committed) :
    commitIfNewer c ticket nowMs r timestampOf = c := by
  apply commitIfNewer_rejects_unchanged
  simp [ticketIsNewer, hc, Nat.not_lt.mpr hle]

theorem commitIfNewer_newer_applies {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c ticket = true) :
    feedFields (commitIfNewer c ticket nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf) := by
  simp [commitIfNewer, h, feedFields]

theorem committedRequestId_monotone {α : Type} (c : FeedCache α)
    (ticket nowMs : Nat) (r : Except String α) (timestampOf : α → String) :
    match c.committedRequestId, (commitIfNewer c ticket nowMs r timestampOf).committedRequestId with
    | none, _ => True
    | some old, none => False
    | some old, some next => old ≤ next := by
  by_cases h : ticketIsNewer c ticket = true
  · simp only [commitIfNewer, if_pos h]
    cases hc : c.committedRequestId with
    | none => trivial
    | some old =>
        simp [ticketIsNewer, hc] at h
        exact Nat.le_of_lt h
  · have hf : ticketIsNewer c ticket = false := Bool.eq_false_iff.mpr (by simpa using h)
    simp only [commitIfNewer, hf, Bool.false_eq_true, if_false]
    cases c.committedRequestId with
    | none => trivial
    | some old => simp

theorem single_request_shared_matches_resolveFeed {α : Type}
    (c : FeedCache α) (ttlMs : Nat) (forceRefresh : Bool)
    (nowMs : Nat) (r : Except String α) (timestampOf : α → String)
    (h : ticketIsNewer c (issueTicket c) = true) :
    feedFields (commitIfNewer c (issueTicket c) nowMs r timestampOf) =
      feedFields (c.applyResult nowMs r timestampOf) := by
  exact commitIfNewer_newer_applies c (issueTicket c) nowMs r timestampOf h

theorem backoffDelayMs_le_cap (n : Nat) : FeedCache.backoffDelayMs n ≤ 8000 := by
  unfold FeedCache.backoffDelayMs
  split
  · decide
  · decide
  · decide
  · decide
  · decide

theorem staleSuppressed_mono {α : Type} (c : FeedCache α) {t1 t2 : Nat}
    (hle : t1 ≤ t2) (h : FeedCache.staleSuppressed c t1 = true) :
    FeedCache.staleSuppressed c t2 = true := by
  unfold FeedCache.staleSuppressed at h ⊢
  cases hg : c.lastGood <;> cases he : c.lastError <;>
    cases hs : c.lastSuccessMonoMs <;> simp_all
  omega

theorem needsRefresh_empty {α : Type} (ttlMs nowMs : Nat) :
    FeedCache.needsRefresh ({} : FeedCache α) nowMs ttlMs = true := by
  simp [FeedCache.needsRefresh]

end Weather
