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


/-- Reserve a unique ticket without changing feed data or failure metadata. -/
def reserveTicket {α : Type} (cache : FeedCache α) : FeedCache α × Nat :=
  ({ cache with nextTicket := cache.nextTicket + 1 }, cache.nextTicket)

/-- A result commits only if its ticket is newer than the committed ticket. -/
def canCommit {α : Type} (cache : FeedCache α) (ticket : Nat) : Bool :=
  ticket > cache.committedTicket

/-- Commit a fetch outcome only when allowed by ticket order. Rejected
outcomes leave the cache completely unchanged; accepted outcomes match
`applyResult` while advancing `committedTicket` and preserving `nextTicket`. -/
def commitResult {α : Type} (cache : FeedCache α) (ticket : Nat)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    : FeedCache α :=
  if cache.canCommit ticket then
    let updated := cache.applyResult nowMs result timestampOf
    { updated with committedTicket := ticket, nextTicket := cache.nextTicket }
  else
    cache

/-- Reference sequential resolution shape for behavior-preservation lemmas. -/
def resolveFeedRef {α : Type} (cache : FeedCache α) (ttlMs : Nat)
    (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) : FeedCache α × FeedState α :=
  let entry :=
    if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
    else cache.applyResult nowMs result timestampOf
  (entry, entry.toStateAt nowMs)

theorem commitResult_rejects_older {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    commitResult cache ticket nowMs result timestampOf = cache := by
  simp [commitResult, canCommit, Nat.not_lt.mpr h]

theorem commitResult_accepts_newer {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : cache.committedTicket < ticket) :
    commitResult cache ticket nowMs result timestampOf =
      { cache.applyResult nowMs result timestampOf with
        committedTicket := ticket, nextTicket := cache.nextTicket } := by
  simp [commitResult, canCommit, h]

theorem committedTicket_monotone {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    cache.committedTicket ≤
      (commitResult cache ticket nowMs result timestampOf).committedTicket := by
  by_cases h : cache.committedTicket < ticket
  · rw [commitResult_accepts_newer cache ticket nowMs result timestampOf h]
    exact Nat.le_of_lt h
  · rw [commitResult_rejects_older cache ticket nowMs result timestampOf (Nat.le_of_not_lt h)]
    exact Nat.le_refl _

theorem commitResult_committedTicket_ge {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    ticket ≤ (commitResult cache ticket nowMs result timestampOf).committedTicket := by
  by_cases h : cache.committedTicket < ticket
  · rw [commitResult_accepts_newer cache ticket nowMs result timestampOf h]
    exact Nat.le_refl _
  · rw [commitResult_rejects_older cache ticket nowMs result timestampOf (Nat.le_of_not_lt h)]
    exact Nat.le_of_not_lt h

theorem rejected_commit_preserves_feed_fields {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    let after := commitResult cache ticket nowMs result timestampOf
    after.lastGood = cache.lastGood ∧ after.lastSuccessAt = cache.lastSuccessAt ∧
    after.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧ after.lastError = cache.lastError ∧
    after.lastFailureMonoMs = cache.lastFailureMonoMs ∧ after.failureCount = cache.failureCount := by
  rw [commitResult_rejects_older cache ticket nowMs result timestampOf h]
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

theorem reserveTicket_monotone {α : Type} (cache : FeedCache α) :
    let (cache', ticket) := reserveTicket cache
    cache.nextTicket = ticket ∧ cache'.nextTicket = ticket + 1 ∧
    cache'.committedTicket = cache.committedTicket ∧ cache'.lastGood = cache.lastGood ∧
    cache'.lastError = cache.lastError ∧ cache'.failureCount = cache.failureCount := by
  simp [reserveTicket]

theorem reserveTicket_unique {α : Type} (cache : FeedCache α) :
    let (_, ticket) := reserveTicket cache
    ticket = cache.nextTicket ∧ (reserveTicket cache).1.nextTicket > ticket := by
  simp [reserveTicket]

theorem resolveFeed_matches_reference {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) :
    (let entry :=
       if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
       else cache.applyResult nowMs result timestampOf
     (entry, entry.toStateAt nowMs)) =
    resolveFeedRef cache ttlMs forceRefresh nowMs result timestampOf := by
  rfl

theorem force_refresh_always_uses_fetch_result {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) (h : forceRefresh = true) :
    (if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
     else cache.applyResult nowMs result timestampOf) =
    cache.applyResult nowMs result timestampOf := by
  simp [h]

theorem stale_suppressed_iff {α : Type} (cache : FeedCache α) (nowMs : Nat) :
    cache.staleSuppressed nowMs = true ↔
      ∃ value err successMs,
        cache.lastGood = some value ∧ cache.lastError = some err ∧
        cache.lastSuccessMonoMs = some successMs ∧ nowMs ≥ successMs ∧
        nowMs - successMs ≥ maxStaleAgeMs := by
  unfold staleSuppressed
  cases cache.lastGood <;> cases cache.lastError <;> cases cache.lastSuccessMonoMs <;>
    simp

theorem stale_suppression_hides_data_keeps_cache {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).data = none ∧
    (cache.toStateAt nowMs).status = .unavailable ∧ cache.lastGood ≠ none := by
  have hiff := (stale_suppressed_iff cache nowMs).mp h
  rcases hiff with ⟨value, err, successMs, hGood, hErr, hMono, _⟩
  constructor
  · simp [toStateAt, h]
  constructor
  · simp [toStateAt, h]
  · simp [hGood]

theorem backoff_unmet_blocks_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = false := by
  simp [needsRefresh, hErr, hFail, Nat.not_lt.mpr hNow, Nat.not_le.mpr hBackoff]

theorem backoff_reached_allows_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs ≥ backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = true := by
  unfold needsRefresh
  simp [hErr, hFail]
  have h1 : ¬ nowMs < failMs := Nat.not_lt.mpr hNow
  simp [h1, hBackoff]

theorem shared_late_older_cannot_overwrite {α : Type}
    (cache : FeedCache α) (tNewer tOlder nowNewer nowOlder : Nat)
    (rNewer rOlder : Except String α) (timestampOf : α → String)
    (hOrder : tOlder < tNewer) :
    let afterNewer := commitResult cache tNewer nowNewer rNewer timestampOf
    commitResult afterNewer tOlder nowOlder rOlder timestampOf = afterNewer := by
  apply commitResult_rejects_older
  exact Nat.le_trans (Nat.le_of_lt hOrder)
    (commitResult_committedTicket_ge cache tNewer nowNewer rNewer timestampOf)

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

/-- Concurrent single-feed resolution. Fetches run without holding a lock;
unique tickets ensure a late older request cannot overwrite a newer committed
result. Returns the post-attempt cache projected at the initial `now`. -/
def resolveShared {α : Type} (cache : IO.Ref (FeedCache α))
    (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
    (fetch : IO (Except String α)) (timestampOf : α → String)
    : IO (FeedState α) := do
  let nowMs ← now
  let cache0 ← cache.get
  if !forceRefresh && !cache0.needsRefresh nowMs ttlMs then
    pure (cache0.toStateAt nowMs)
  else
    let ticket ← cache.modifyGet fun c =>
      let (c', t) := FeedCache.reserveTicket c
      (t, c')
    let result ← fetch
    let after ← cache.modifyGet fun c =>
      let c' := FeedCache.commitResult c ticket nowMs result timestampOf
      (c', c')
    pure (after.toStateAt nowMs)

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
