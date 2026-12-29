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

end FeedCache

/-- Monotone ticket for one refresh attempt. -/
def issueTicket {α : Type} (c : FeedCache α) : Nat :=
  c.nextRequestId + 1

/-- A ticket may commit only if it is strictly newer than the last commit. -/
def ticketIsNewer {α : Type} (c : FeedCache α) (ticket : Nat) : Bool :=
  match c.committedRequestId with
  | none => true
  | some committed => decide (committed < ticket)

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

/-- Well-formed cache: a committed ticket never exceeds the issued counter. -/
def WellFormed {α : Type} (c : FeedCache α) : Prop :=
  match c.committedRequestId with
  | none => True
  | some committed => committed ≤ c.nextRequestId

/-- Concurrent single-feed entry point. Planning and committing are each one
atomic ref update; `fetch` runs outside the atomic sections so requests overlap.
A single entry timestamp is used for planning, commit, and returned state. -/
def resolveShared {α : Type}
    (ref : IO.Ref (FeedCache α)) (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let requestNow ← now
  let plan ← ref.modifyGet (fun cache =>
    let p := planShared cache requestNow ttlMs forceRefresh
    let next := match p with
      | .serve c => c
      | .fetch c _ => c
    (p, next))
  match plan with
  | .serve c => pure (c.toStateAt requestNow)
  | .fetch _ ticket =>
      let result ← fetch
      let committed ← ref.modifyGet (fun current =>
        let updated := commitIfNewer current ticket requestNow result timestampOf
        (updated, updated))
      pure (committed.toStateAt requestNow)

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
