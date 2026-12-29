import Weather.Domain
import Std.Sync.Mutex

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
  /-- Next ticket to hand out to a shared-resolution fetch request. -/
  nextTicket : Nat := 0
  /-- Greatest ticket that has committed a result to this shared cache. -/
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
      { lastGood := some value
        lastSuccessAt := some (timestampOf value)
        lastSuccessMonoMs := some nowMs
        lastError := none
        lastFailureMonoMs := none
        failureCount := 0
        nextTicket := cache.nextTicket
        committedTicket := cache.committedTicket
      }
  | .error err =>
      { cache with
          lastError := some err
          lastFailureMonoMs := some nowMs
          failureCount := cache.failureCount + 1 }

/-- Decision helper: should a resolution attempt contact upstream? -/
def shouldFetch {α : Type} (cache : FeedCache α) (nowMs : Nat) (ttlMs : Nat)
    (forceRefresh : Bool) : Bool :=
  forceRefresh || cache.needsRefresh nowMs ttlMs

/-- Decision helper: may a fetch holding `ticket` commit over this cache? -/
def acceptsCommit {α : Type} (cache : FeedCache α) (ticket : Nat) : Bool :=
  ticket > cache.committedTicket

/-- Commit a fetch result only when its ticket is newer than the last committed
ticket. Older or duplicate tickets leave the current cache untouched. -/
def commitIfNewer {α : Type} (current : FeedCache α) (ticket : Nat) (nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) : FeedCache α :=
  if current.acceptsCommit ticket then
    let next := current.applyResult nowMs result timestampOf
    { next with
        nextTicket := current.nextTicket
        committedTicket := ticket }
  else
    current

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


/-! ## Universal properties of decision and cache helpers -/

namespace FeedCache

theorem shouldFetch_force {α : Type} (cache : FeedCache α) (nowMs ttlMs : Nat) :
    cache.shouldFetch nowMs ttlMs true = true := by
  simp [shouldFetch]

theorem shouldFetch_fresh_within_ttl {α : Type} (cache : FeedCache α) (nowMs ttlMs : Nat)
    (value : α) (successMs : Nat)
    (hErr : cache.lastError = none)
    (hGood : cache.lastGood = some value)
    (hSuccess : cache.lastSuccessMonoMs = some successMs)
    (hAfter : successMs ≤ nowMs)
    (hWithin : nowMs - successMs < ttlMs) :
    cache.shouldFetch nowMs ttlMs false = false := by
  simp [shouldFetch, needsRefresh, hErr, hGood, hSuccess,
    Nat.not_lt.mpr hAfter, Nat.not_le.mpr hWithin]

theorem shouldFetch_fresh_at_ttl {α : Type} (cache : FeedCache α) (nowMs ttlMs : Nat)
    (value : α) (successMs : Nat)
    (hErr : cache.lastError = none)
    (hGood : cache.lastGood = some value)
    (hSuccess : cache.lastSuccessMonoMs = some successMs)
    (hAfter : successMs ≤ nowMs)
    (hExpired : ttlMs ≤ nowMs - successMs) :
    cache.shouldFetch nowMs ttlMs false = true := by
  simp [shouldFetch, needsRefresh, hErr, hGood, hSuccess,
    Nat.not_lt.mpr hAfter, hExpired]

theorem shouldFetch_backoff_before_deadline {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hAfter : failMs ≤ nowMs)
    (hBefore : nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.shouldFetch nowMs ttlMs false = false := by
  simp [shouldFetch, needsRefresh, hErr, hFail,
    Nat.not_lt.mpr hAfter, Nat.not_le.mpr hBefore]

theorem shouldFetch_backoff_at_deadline {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hAfter : failMs ≤ nowMs)
    (hReached : backoffDelayMs cache.failureCount ≤ nowMs - failMs) :
    cache.shouldFetch nowMs ttlMs false = true := by
  simp [shouldFetch, needsRefresh, hErr, hFail,
    Nat.not_lt.mpr hAfter, hReached]

theorem toStateAt_unavailable_of_staleSuppressed {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).status = .unavailable ∧
      (cache.toStateAt nowMs).data = none := by
  simp [toStateAt, h]

theorem toStateAt_eq_toState_of_not_suppressed {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = false) :
    cache.toStateAt nowMs = cache.toState := by
  simp [toStateAt, h]

theorem acceptsCommit_rejects_old {α : Type} (cache : FeedCache α) (ticket : Nat)
    (h : ticket ≤ cache.committedTicket) :
    cache.acceptsCommit ticket = false := by
  simp [acceptsCommit, Nat.not_lt.mpr h]

theorem acceptsCommit_accepts_newer {α : Type} (cache : FeedCache α) (ticket : Nat)
    (h : cache.committedTicket < ticket) :
    cache.acceptsCommit ticket = true := by
  simp [acceptsCommit, h]

theorem commitIfNewer_rejects_old {α : Type} (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : current.committedTicket ≥ ticket) :
    current.commitIfNewer ticket nowMs result timestampOf = current := by
  simp [commitIfNewer, acceptsCommit, Nat.not_lt.mpr h]

theorem commitIfNewer_committedTicket {α : Type} (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : current.committedTicket < ticket) :
    (current.commitIfNewer ticket nowMs result timestampOf).committedTicket = ticket := by
  simp [commitIfNewer, acceptsCommit, h]

theorem commitIfNewer_monotone {α : Type} (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) :
    current.committedTicket ≤
      (current.commitIfNewer ticket nowMs result timestampOf).committedTicket := by
  unfold commitIfNewer
  split
  · rename_i h
    have hlt : current.committedTicket < ticket := by
      simpa [acceptsCommit] using h
    simpa using Nat.le_of_lt hlt
  · exact Nat.le_refl _

theorem applyResult_ok_clears_failure {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String) :
    let next := cache.applyResult nowMs (.ok value) timestampOf
    next.lastError = none ∧ next.lastFailureMonoMs = none ∧
      next.failureCount = 0 ∧ next.lastGood = some value ∧
      next.lastSuccessAt = some (timestampOf value) ∧
      next.lastSuccessMonoMs = some nowMs := by
  simp [applyResult]

theorem applyResult_error_preserves_good {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (err : String) (timestampOf : α → String) :
    let next := cache.applyResult nowMs (.error err) timestampOf
    next.lastGood = cache.lastGood ∧
      next.lastSuccessAt = cache.lastSuccessAt ∧
      next.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧
      next.lastError = some err ∧
      next.lastFailureMonoMs = some nowMs ∧
      next.failureCount = cache.failureCount + 1 := by
  simp [applyResult]

end FeedCache

/-- Global lock protecting all shared cache refs during short metadata updates.
Fetches themselves run outside the lock, so requests may overlap. -/
private initialize sharedCacheLock : Std.Mutex Unit ← Std.Mutex.new ()

/-- Resolve a feed backed by a shared cache ref. Overlapping requests are
allowed to fetch concurrently; each fetch receives a monotonic ticket and may
commit only if no newer ticket has already committed. A late older completion
is discarded and the caller observes the current committed state instead. -/
def resolveShared {α : Type} (cacheRef : IO.Ref (FeedCache α)) (ttlMs : Nat)
    (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let plan ← sharedCacheLock.atomically (m := IO) do
    liftM (do
      let current ← cacheRef.get
      if current.shouldFetch nowMs ttlMs forceRefresh then
        let ticket := current.nextTicket + 1
        cacheRef.set { current with nextTicket := ticket }
        pure (current, some ticket)
      else
        pure (current, (none : Option Nat)) : IO (FeedCache α × Option Nat))
  match plan.2 with
  | none => pure (plan.1.toStateAt nowMs)
  | some ticket =>
      let result ← fetch
      let final ← sharedCacheLock.atomically (m := IO) do
        liftM (do
          let current ← cacheRef.get
          if current.acceptsCommit ticket then
            let next := current.commitIfNewer ticket nowMs result timestampOf
            cacheRef.set next
            pure next
          else
            pure current : IO (FeedCache α))
      pure (final.toStateAt nowMs)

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
