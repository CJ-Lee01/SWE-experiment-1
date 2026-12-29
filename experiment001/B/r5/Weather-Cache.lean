import Weather.Domain

namespace Weather

/-- Cached state for one feed. `lastSuccessMonoMs` records when the last
successful fetch happened; failed refreshes leave it unchanged and schedule
retries with exponential backoff tracked by `consecutiveFailures` and
`lastFailureMonoMs`. -/
structure FeedCache (α : Type) where
  lastGood : Option α := none
  lastSuccessAt : Option String := none
  lastSuccessMonoMs : Option Nat := none
  lastError : Option String := none
  consecutiveFailures : Nat := 0
  lastFailureMonoMs : Option Nat := none
  deriving Repr

namespace FeedCache

/-- Retry delay after the given number of consecutive failures: 1000 ms doubling
from the failed attempt, capped at 8000 ms. Zero failures means no delay. -/
def retryDelayMs (failures : Nat) : Nat :=
  match failures with
  | 0 => 0
  | 1 => 1000
  | 2 => 2000
  | 3 => 4000
  | _ => 8000

/-- True while a recorded failure's backoff deadline has not been reached.
The deadline is inclusive: fetching is allowed once `nowMs ≥ failedAt + delay`. -/
def backoffActive {α : Type} (cache : FeedCache α) (nowMs : Nat) : Bool :=
  match cache.lastError, cache.lastFailureMonoMs, cache.consecutiveFailures with
  | some _, some failedAt, n =>
      if n == 0 then false else nowMs < failedAt + retryDelayMs n
  | _, _, _ => false

/-- True when this feed needs a fetch: backoff has elapsed for a recorded failure,
an error has no failure metadata, or cache is missing/expired. False while an
active backoff is waiting or the cached value is fresh. -/
def needsRefresh {α : Type} (cache : FeedCache α) (nowMs : Nat) (ttlMs : Nat) : Bool :=
  if cache.backoffActive nowMs then false
  else if cache.lastError.isSome then true
  else match cache.lastGood, cache.lastSuccessMonoMs with
  | none, _ => true
  | some _, none => true
  | some _, some successMs =>
      nowMs < successMs || nowMs - successMs >= ttlMs

/-- Maximum age (ms) at which stale fallback data may still be shown. -/
def maxStaleAgeMs : Nat := 60000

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

/-- Age-aware projection: stale fallback data is suppressed to `unavailable`
(without data) once its age reaches `maxStaleAgeMs`, while the retained fields
remain those of the cache. Fresh and data-less states are unchanged. -/
def toStateAt {α : Type} (cache : FeedCache α) (nowMs : Nat) : FeedState α :=
  match cache.lastGood, cache.lastError, cache.lastSuccessMonoMs with
  | some _, some _, some successMs =>
      if nowMs >= successMs && nowMs - successMs >= maxStaleAgeMs then
        { status := .unavailable
          data := none
          lastSuccessAt := cache.lastSuccessAt
          error := cache.lastError }
      else toState cache
  | _, _, _ => toState cache

/-- Apply one fetch outcome at the given monotonic timestamp. -/
def applyResult {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) : FeedCache α :=
  match result with
  | .ok value =>
      { lastGood := some value
        lastSuccessAt := some (timestampOf value)
        lastSuccessMonoMs := some nowMs
        lastError := none
        consecutiveFailures := 0
        lastFailureMonoMs := none
      }
  | .error err =>
      { cache with
          lastError := some err
          consecutiveFailures := cache.consecutiveFailures + 1
          lastFailureMonoMs := some nowMs }

/-- Most recent committed outcome time, used as the shared-cache commit
watermark. -/
def latestOutcomeMonoMs {α : Type} (cache : FeedCache α) : Option Nat :=
  match cache.lastSuccessMonoMs, cache.lastFailureMonoMs with
  | none, none => none
  | some a, none => some a
  | none, some b => some b
  | some a, some b => some (max a b)

end FeedCache

/-- True when the outcome metadata of two caches is equal; used to detect
whether another call committed while a fetch was in flight. -/
def sameOutcomeMetadata {α : Type} (a b : FeedCache α) : Bool :=
  a.lastSuccessMonoMs == b.lastSuccessMonoMs &&
  a.lastFailureMonoMs == b.lastFailureMonoMs &&
  a.consecutiveFailures == b.consecutiveFailures &&
  a.lastError == b.lastError &&
  a.lastSuccessAt == b.lastSuccessAt

/-- Resolve one feed for a request: reuse cache when fresh or within failure
backoff, otherwise refresh. `forceRefresh` bypasses the TTL and active backoff
but still falls back to stale data on failure. -/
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


/-- Resolve one feed through a shared cache reference. Overlapping fetches are
allowed because no lock is held while `fetch` runs. Each attempt is ordered by
the `now` sample taken before its fetch; after a concurrent change, an attempt
may update the shared cache only if its start time is strictly newer than the
current committed outcome watermark. An older completion therefore never
overwrites a newer committed success or failure. The returned state reflects
the cache committed in `ref` when the call returns, projected at this call's
`now` sample. -/
def resolveShared {α : Type} (ref : IO.Ref (FeedCache α)) (ttlMs : Nat)
    (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let snapshot ← ref.get
  if !forceRefresh && !snapshot.needsRefresh nowMs ttlMs then
    pure (snapshot.toStateAt nowMs)
  else
    let result ← fetch
    let state ← ref.modifyGet fun current =>
      let unchanged := sameOutcomeMetadata snapshot current
      let newerCommitted :=
        match current.latestOutcomeMonoMs with
        | none => false
        | some latest => nowMs <= latest
      if unchanged || !newerCommitted then
        let updated := current.applyResult nowMs result timestampOf
        (updated.toStateAt nowMs, updated)
      else
        (current.toStateAt nowMs, current)
    pure state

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
