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
  /-- Highest request id issued by `resolveShared`. -/
  nextRequestId : Nat := 0
  /-- Highest request id whose outcome has been committed. -/
  committedRequestId : Nat := 0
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
          failureCount := 0 }
  | .error err =>
      { cache with
          lastError := some err
          lastFailureMonoMs := some nowMs
          failureCount := cache.failureCount + 1 }


theorem backoffDelayMs_pos (n : Nat) (h : 0 < n) : 0 < backoffDelayMs n := by
  cases n with
  | zero => omega
  | succ k =>
    cases k with
    | zero => simp [backoffDelayMs]
    | succ k =>
      cases k with
      | zero => simp [backoffDelayMs]
      | succ k =>
        cases k with
        | zero => simp [backoffDelayMs]
        | succ k => simp [backoffDelayMs]

theorem backoffDelayMs_le_cap (n : Nat) : backoffDelayMs n <= 8000 := by
  cases n with
  | zero => simp [backoffDelayMs]
  | succ k =>
    cases k with
    | zero => simp [backoffDelayMs]
    | succ k =>
      cases k with
      | zero => simp [backoffDelayMs]
      | succ k =>
        cases k with
        | zero => simp [backoffDelayMs]
        | succ k => simp [backoffDelayMs]

theorem applyResult_ok_fields {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String) :
    let next := applyResult cache nowMs (.ok value) timestampOf
    next.lastGood = some value ∧
    next.lastSuccessAt = some (timestampOf value) ∧
    next.lastSuccessMonoMs = some nowMs ∧
    next.lastError = none ∧
    next.lastFailureMonoMs = none ∧
    next.failureCount = 0 := by
  simp [applyResult]

theorem applyResult_error_preserves_good {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    let next := applyResult cache nowMs (.error err) timestampOf
    next.lastGood = cache.lastGood ∧
    next.lastSuccessAt = cache.lastSuccessAt ∧
    next.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧
    next.lastError = some err ∧
    next.lastFailureMonoMs = some nowMs ∧
    next.failureCount = cache.failureCount + 1 := by
  simp [applyResult]

theorem applyResult_ok_not_suppressed {α : Type} (cache : FeedCache α)
    (nowMs queryMs : Nat) (value : α) (timestampOf : α → String) :
    (applyResult cache nowMs (.ok value) timestampOf).staleSuppressed queryMs = false := by
  simp [staleSuppressed, applyResult]

theorem applyResult_ok_fresh_within_ttl {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (value : α) (timestampOf : α → String)
    (ttlMs : Nat) (h : 0 < ttlMs) :
    (applyResult cache nowMs (.ok value) timestampOf).needsRefresh nowMs ttlMs = false := by
  simp [needsRefresh, applyResult]
  omega

theorem applyResult_error_backs_off {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    (applyResult cache nowMs (.error err) timestampOf).needsRefresh nowMs 0 = false := by
  simp [needsRefresh, applyResult]
  exact Nat.pos_iff_ne_zero.mp
    (backoffDelayMs_pos (cache.failureCount + 1) (by omega))

theorem staleSuppressed_iff {α : Type} (cache : FeedCache α) (nowMs : Nat) :
    cache.staleSuppressed nowMs = true ↔
      ∃ value err successMs,
        cache.lastGood = some value ∧
        cache.lastError = some err ∧
        cache.lastSuccessMonoMs = some successMs ∧
        nowMs >= successMs ∧
        nowMs - successMs >= maxStaleAgeMs := by
  cases hgood : cache.lastGood <;>
    cases herr : cache.lastError <;>
    cases hms : cache.lastSuccessMonoMs <;>
    simp [staleSuppressed, hgood, herr, hms, maxStaleAgeMs]

theorem toStateAt_suppressed {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).status = .unavailable ∧
    (cache.toStateAt nowMs).data = none := by
  simp [toStateAt, h]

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

/-- Concurrent single-feed entry point. Overlapping upstream fetches are
allowed. Each started refresh reserves a monotonically increasing request id,
and an outcome is committed only if its id is newer than the last committed
outcome, so an older request finishing late cannot overwrite a newer result.
TTL, force refresh, stale age and failure backoff use the same helpers as
`resolveFeed`. -/
def resolveShared {α : Type} (cache : IO.Ref (FeedCache α)) (ttlMs : Nat)
    (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let decision ← cache.modifyGet fun current =>
    if !forceRefresh && !current.needsRefresh nowMs ttlMs then
      ((none, current), current)
    else
      let id := current.nextRequestId + 1
      ((some id, current), { current with nextRequestId := id })
  match decision with
  | (none, snapshot) =>
      pure (snapshot.toStateAt nowMs)
  | (some id, _) =>
      let result ← fetch
      let finalCache ← cache.modifyGet fun current =>
        if id > current.committedRequestId then
          let updated :=
            { (current.applyResult nowMs result timestampOf) with
                committedRequestId := id }
          (updated, updated)
        else
          (current, current)
      pure (finalCache.toStateAt nowMs)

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
