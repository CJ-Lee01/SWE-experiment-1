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
      }
  | .error err =>
      { cache with
          lastError := some err
          lastFailureMonoMs := some nowMs
          failureCount := cache.failureCount + 1 }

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
  pure (entry, entry.toState)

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
