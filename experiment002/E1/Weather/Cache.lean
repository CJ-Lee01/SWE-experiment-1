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
  nextTicket : Nat := 1
  committedTicket : Nat := 0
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
      { cache with
          lastGood := some value
          lastSuccessAt := some (timestampOf value)
          lastSuccessMonoMs := some nowMs
          lastError := none
          lastFailureMonoMs := none
          failureCount := 0
      }
  | .error err =>
      { cache with
          lastError := some err
          lastFailureMonoMs := some nowMs
          failureCount := cache.failureCount + 1 }


/-- Reserve a ticket without touching cached feed data or failure state. -/
def reserveTicket {α : Type} (cache : FeedCache α) : FeedCache α × Nat :=
  ({ cache with nextTicket := cache.nextTicket + 1 }, cache.nextTicket)

/-- A result may commit only if its ticket is newer than every committed ticket. -/
def canCommit {α : Type} (cache : FeedCache α) (ticket : Nat) : Bool :=
  decide (cache.committedTicket < ticket)

/-- Apply an outcome only when permitted by ticket order. Rejected results leave
all cache fields and ordering metadata unchanged. Commits apply to the supplied
(atomically reread) current cache, preserve `nextTicket`, and advance
`committedTicket`. -/
def commitResult {α : Type} (cache : FeedCache α) (ticket : Nat)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    : FeedCache α :=
  if cache.canCommit ticket then
    let updated := cache.applyResult nowMs result timestampOf
    { updated with committedTicket := ticket, nextTicket := cache.nextTicket }
  else cache

-- Decision-helper theorems (universal over all types/states).

theorem canCommit_eq_true_iff {α : Type} (cache : FeedCache α) (ticket : Nat) :
    cache.canCommit ticket = true ↔ cache.committedTicket < ticket := by
  simp [canCommit]

theorem applyResult_preserves_tickets {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    (cache.applyResult nowMs result timestampOf).nextTicket = cache.nextTicket ∧
    (cache.applyResult nowMs result timestampOf).committedTicket = cache.committedTicket := by
  cases result <;> simp [applyResult]

theorem commitResult_rejects_older {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    commitResult cache ticket nowMs result timestampOf = cache := by
  have hnot : ¬ cache.committedTicket < ticket := by omega
  simp [commitResult, canCommit, hnot]

theorem commitResult_accepts_newer {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : cache.committedTicket < ticket) :
    commitResult cache ticket nowMs result timestampOf =
      { cache.applyResult nowMs result timestampOf with
        committedTicket := ticket
        nextTicket := cache.nextTicket } := by
  simp [commitResult, canCommit, h]

theorem commitResult_committedTicket_eq_max {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    (commitResult cache ticket nowMs result timestampOf).committedTicket =
      max cache.committedTicket ticket := by
  unfold commitResult
  by_cases h : cache.committedTicket < ticket
  · have hmax : max cache.committedTicket ticket = ticket := Nat.max_eq_right (Nat.le_of_lt h)
    simp [canCommit, h, hmax]
  · have hle : ticket ≤ cache.committedTicket := Nat.le_of_not_lt h
    have hmax : max cache.committedTicket ticket = cache.committedTicket := Nat.max_eq_left hle
    simp [canCommit, h, hmax]

theorem commitResult_committedTicket_monotone {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    cache.committedTicket ≤
      (commitResult cache ticket nowMs result timestampOf).committedTicket := by
  rw [commitResult_committedTicket_eq_max]
  exact Nat.le_max_left _ _

theorem commitResult_nextTicket_never_lowers {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    (commitResult cache ticket nowMs result timestampOf).nextTicket = cache.nextTicket := by
  unfold commitResult
  split <;> simp

theorem rejected_commit_preserves_feed_fields {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    let after := commitResult cache ticket nowMs result timestampOf
    after.lastGood = cache.lastGood ∧
    after.lastSuccessAt = cache.lastSuccessAt ∧
    after.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧
    after.lastError = cache.lastError ∧
    after.lastFailureMonoMs = cache.lastFailureMonoMs ∧
    after.failureCount = cache.failureCount ∧
    after.nextTicket = cache.nextTicket := by
  rw [commitResult_rejects_older cache ticket nowMs result timestampOf h]
  simp

theorem reserveTicket_monotone {α : Type} (cache : FeedCache α) :
    let r := reserveTicket cache
    cache.nextTicket = r.2 ∧
    r.1.nextTicket = r.2 + 1 ∧
    r.1.committedTicket = cache.committedTicket ∧
    r.1.lastGood = cache.lastGood ∧
    r.1.lastError = cache.lastError ∧
    r.1.failureCount = cache.failureCount := by
  simp [reserveTicket]

theorem reserveTicket_unique {α : Type} (cache : FeedCache α) :
    (reserveTicket cache).2 = cache.nextTicket ∧
    (reserveTicket cache).1.nextTicket > (reserveTicket cache).2 := by
  simp [reserveTicket]

theorem stale_suppressed_iff {α : Type} (cache : FeedCache α) (nowMs : Nat) :
    cache.staleSuppressed nowMs = true ↔
      ∃ value err successMs,
        cache.lastGood = some value ∧
        cache.lastError = some err ∧
        cache.lastSuccessMonoMs = some successMs ∧
        nowMs ≥ successMs ∧ nowMs - successMs ≥ maxStaleAgeMs := by
  cases hg : cache.lastGood <;> cases he : cache.lastError <;>
    cases hs : cache.lastSuccessMonoMs <;>
    simp [staleSuppressed, hg, he, hs, maxStaleAgeMs]

theorem stale_suppression_hides_data_keeps_cache {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).data = none ∧
    (cache.toStateAt nowMs).status = .unavailable ∧
    cache.lastGood ≠ none := by
  obtain ⟨value, err, successMs, hg, _, _, _, _⟩ :=
    (stale_suppressed_iff cache nowMs).mp h
  simp [toStateAt, h, hg]

theorem needsRefresh_error_some {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (h : cache.lastError = some err) :
    cache.needsRefresh nowMs ttlMs =
      match cache.lastFailureMonoMs with
      | some failMs => nowMs < failMs || nowMs - failMs >= backoffDelayMs cache.failureCount
      | none => true := by
  simp [needsRefresh, h]

theorem needsRefresh_ok_fresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (value : α) (successMs : Nat)
    (hErr : cache.lastError = none) (hg : cache.lastGood = some value)
    (hs : cache.lastSuccessMonoMs = some successMs) :
    cache.needsRefresh nowMs ttlMs =
      (nowMs < successMs || nowMs - successMs >= ttlMs) := by
  simp [needsRefresh, hErr, hg, hs]

theorem fresh_without_force_serves_cache {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (hNoErr : cache.lastError = none) :
    cache.toStateAt nowMs = cache.toState := by
  simp [toStateAt, staleSuppressed, hNoErr]

theorem force_refresh_always_uses_fetch_result {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) (h : forceRefresh = true) :
    (if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
     else cache.applyResult nowMs result timestampOf) =
    cache.applyResult nowMs result timestampOf := by
  simp [h]

theorem backoff_unmet_blocks_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = false := by
  have h1 : ¬ nowMs < failMs := Nat.not_lt.mpr hNow
  have h2 : ¬ nowMs - failMs >= backoffDelayMs cache.failureCount := Nat.not_le.mpr hBackoff
  simp [needsRefresh, hErr, hFail, h1, h2]

theorem clock_regression_forces_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hClock : nowMs < failMs) :
    cache.needsRefresh nowMs ttlMs = true := by
  simp [needsRefresh, hErr, hFail, hClock]

theorem backoff_reached_allows_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs ≥ backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = true := by
  have h1 : ¬ nowMs < failMs := Nat.not_lt.mpr hNow
  simp [needsRefresh, hErr, hFail, h1, hBackoff]

theorem shared_late_older_cannot_overwrite {α : Type}
    (cache : FeedCache α) (tNewer tOlder nowNewer nowOlder : Nat)
    (rNewer rOlder : Except String α) (timestampOf : α → String)
    (hOrder : tOlder < tNewer) :
    let afterNewer := commitResult cache tNewer nowNewer rNewer timestampOf
    commitResult afterNewer tOlder nowOlder rOlder timestampOf = afterNewer := by
  dsimp only
  have hcomm := commitResult_committedTicket_eq_max cache tNewer nowNewer rNewer timestampOf
  have hge : tNewer ≤ (commitResult cache tNewer nowNewer rNewer timestampOf).committedTicket := by
    rw [hcomm]
    exact Nat.le_max_right _ _
  exact commitResult_rejects_older _ tOlder nowOlder rOlder timestampOf
    (Nat.le_trans (Nat.le_of_lt hOrder) hge)

theorem shared_commit_max_ticket_order_independent {α : Type}
    (cache : FeedCache α) (t1 t2 now1 now2 : Nat)
    (r1 r2 : Except String α) (timestampOf : α → String) :
    let a := commitResult (commitResult cache t1 now1 r1 timestampOf)
        t2 now2 r2 timestampOf
    let b := commitResult (commitResult cache t2 now2 r2 timestampOf)
        t1 now1 r1 timestampOf
    a.committedTicket = b.committedTicket ∧
    a.committedTicket = max (max cache.committedTicket t1) t2 := by
  dsimp only
  rw [commitResult_committedTicket_eq_max, commitResult_committedTicket_eq_max,
      commitResult_committedTicket_eq_max, commitResult_committedTicket_eq_max]
  constructor <;> omega

end FeedCache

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

/-- Concurrent single-feed resolution. Fetches overlap without holding a lock;
tickets are reserved atomically and commits compare-and-swap atomically so a
late older result can never overwrite a newer committed result. -/
def resolveShared {α : Type}
    (cache : IO.Ref (FeedCache α))
    (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat)
    (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let cache0 ← cache.get
  if !forceRefresh && !cache0.needsRefresh nowMs ttlMs then
    pure (cache0.toStateAt nowMs)
  else
    let ticket ← cache.modifyGet fun c =>
      let (c', t) := c.reserveTicket
      (t, c')
    let result ← fetch
    cache.modifyGet fun current =>
      let updated := FeedCache.commitResult current ticket nowMs result timestampOf
      (updated.toStateAt nowMs, updated)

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

end Weather
