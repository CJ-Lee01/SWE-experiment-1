import Weather.Domain

namespace Weather

/-- Cached state for one feed. `lastSuccessMonoMs` records when the last
successful fetch happened; failed refreshes leave it unchanged and track
consecutive failures for exponential backoff. -/
structure FeedCache (α : Type) where
  lastGood : Option α := none
  lastSuccessAt : Option String := none
  lastSuccessMonoMs : Option Nat := none
  lastError : Option String := none
  failureCount : Nat := 0
  lastFailureMonoMs : Option Nat := none
  /-- Monotonic timestamp of the most recently committed refresh outcome.
  Shared refreshes use this to reject older completions that finish late. -/
  lastCommitMonoMs : Option Nat := none
  deriving Repr

/-- Exponential backoff in milliseconds from a failed attempt: 1000 ms for
failure counts 0 or 1, then doubling (2000, 4000) capped at 8000 ms. -/
def backoffMs (failures : Nat) : Nat :=
  match failures with
  | 0 => 1000
  | n + 1 => min 8000 (1000 * 2 ^ n)

/-- Maximum age (inclusive threshold) at which stale cached data may still be
served. Once age since the last success reaches this value, stale data is
suppressed and reported as unavailable while the cache is retained. -/
def staleMaxAgeMs : Nat := 60000

namespace FeedCache

/-- True when this feed has no usable cached value, its TTL has expired, or
its most recent refresh failed and the backoff deadline (inclusive) has been
reached. `forceRefresh` is handled by `resolveFeed` and bypasses this check. -/
def needsRefresh {α : Type} (cache : FeedCache α) (nowMs : Nat) (ttlMs : Nat) : Bool :=
  match cache.lastError with
  | some _ =>
      match cache.lastFailureMonoMs with
      | none => true
      | some failMs => failMs + backoffMs cache.failureCount ≤ nowMs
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
        failureCount := 0
        lastFailureMonoMs := none
        lastCommitMonoMs := some nowMs
      }
  | .error err =>
      { cache with
        lastError := some err
        failureCount := cache.failureCount + 1
        lastFailureMonoMs := some nowMs
        lastCommitMonoMs := some nowMs
      }

/-- Commit a refresh outcome only if it is not older than the most recently
committed outcome. Older completions leave the cache completely unchanged. -/
def commitIfNewer {α : Type} (cache : FeedCache α) (nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) : FeedCache α :=
  match cache.lastCommitMonoMs with
  | some prev => if nowMs < prev then cache else cache.applyResult nowMs result timestampOf
  | none => cache.applyResult nowMs result timestampOf

/-- Time-aware public projection. Stale cached data older than or equal to
`staleMaxAgeMs` is suppressed to `.unavailable` (data `none`), retaining the
cache itself and preserving its metadata/error. Fresh data and recent stale
data keep their prior projections. -/
def toStateAt {α : Type} (cache : FeedCache α) (nowMs : Nat) : FeedState α :=
  match cache.lastError, cache.lastGood with
  | some _, some value =>
      match cache.lastSuccessMonoMs with
      | some ms =>
          if ms + staleMaxAgeMs ≤ nowMs then
            { status := .unavailable
              data := none
              lastSuccessAt := cache.lastSuccessAt
              error := cache.lastError }
          else
            { status := .stale
              data := some value
              lastSuccessAt := cache.lastSuccessAt
              error := cache.lastError }
      | none =>
          { status := .stale
            data := some value
            lastSuccessAt := cache.lastSuccessAt
            error := cache.lastError }
  | some _, none =>
      { status := .unavailable
        data := none
        lastSuccessAt := cache.lastSuccessAt
        error := cache.lastError }
  | none, some value =>
      { status := .fresh
        data := some value
        lastSuccessAt := cache.lastSuccessAt
        error := cache.lastError }
  | none, none =>
      { status := .unavailable
        data := none
        lastSuccessAt := cache.lastSuccessAt
        error := cache.lastError }

end FeedCache

theorem applyResult_error_preserves {α : Type} (c : FeedCache α) (nowMs : Nat)
    (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.applyResult nowMs (.error err) timestampOf).lastSuccessAt = c.lastSuccessAt ∧
    (c.applyResult nowMs (.error err) timestampOf).lastSuccessMonoMs = c.lastSuccessMonoMs ∧
    (c.applyResult nowMs (.error err) timestampOf).lastError = some err := by
  simp [FeedCache.applyResult]

theorem applyResult_ok_fresh {α : Type} (c : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).toState.status = .fresh ∧
    (c.applyResult nowMs (.ok value) timestampOf).toState.data = some value ∧
    (c.applyResult nowMs (.ok value) timestampOf).toState.lastSuccessAt =
      some (timestampOf value) ∧
    (c.applyResult nowMs (.ok value) timestampOf).toState.error = none ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastSuccessMonoMs = some nowMs := by
  simp [FeedCache.applyResult, FeedCache.toState]

theorem applyResult_error_with_good_is_stale {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (value : α) (timestampOf : α → String)
    (hgood : c.lastGood = some value) :
    (c.applyResult nowMs (.error err) timestampOf).toState.status = .stale ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.data = some value ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.lastSuccessAt =
      c.lastSuccessAt ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.error = some err ∧
    (c.applyResult nowMs (.error err) timestampOf).lastSuccessMonoMs =
      c.lastSuccessMonoMs := by
  simp [FeedCache.applyResult, FeedCache.toState, hgood]

theorem applyResult_error_without_good_is_unavailable {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String)
    (hgood : c.lastGood = none) :
    (c.applyResult nowMs (.error err) timestampOf).toState.status = .unavailable ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.data = none ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.lastSuccessAt =
      c.lastSuccessAt ∧
    (c.applyResult nowMs (.error err) timestampOf).toState.error = some err ∧
    (c.applyResult nowMs (.error err) timestampOf).lastSuccessMonoMs =
      c.lastSuccessMonoMs := by
  simp [FeedCache.applyResult, FeedCache.toState, hgood]

/-- Backoff delays are 1000, 2000, 4000, then capped at 8000 ms. -/
theorem backoffMs_values :
    backoffMs 0 = 1000 ∧ backoffMs 1 = 1000 ∧ backoffMs 2 = 2000 ∧
    backoffMs 3 = 4000 ∧ backoffMs 4 = 8000 ∧ backoffMs 5 = 8000 := by
  decide

theorem backoffMs_bounds (n : Nat) :
    1000 ≤ backoffMs n ∧ backoffMs n ≤ 8000 := by
  cases n with
  | zero => decide
  | succ n =>
      simp only [backoffMs]
      constructor
      · apply Nat.le_min.mpr
        constructor
        · decide
        · have hpos : 0 < 2 ^ n := Nat.pow_pos (by decide)
          have hge : 1 ≤ 2 ^ n := hpos
          have hmul := Nat.mul_le_mul_left 1000 hge
          simpa using hmul
      · exact Nat.min_le_left 8000 (1000 * 2 ^ n)

theorem backoffMs_doubles_until_cap (n : Nat) :
    backoffMs (n + 2) = min 8000 (2 * backoffMs (n + 1)) := by
  have hmin : ∀ x : Nat, min 8000 (2 * min 8000 x) = min 8000 (2 * x) := by
    intro x
    by_cases hx : x ≤ 8000
    · rw [Nat.min_eq_right hx]
    · have hx' : 8000 < x := Nat.lt_of_not_ge hx
      rw [Nat.min_eq_left (Nat.le_of_lt hx')]
      have h2 : 8000 < 2 * x := by omega
      rw [Nat.min_eq_left (Nat.le_of_lt h2)]
      rw [Nat.min_eq_left (by omega : 8000 ≤ 2 * 8000)]
  have hstep : n + 2 = (n + 1) + 1 := by omega
  rw [hstep]
  simp only [backoffMs]
  rw [Nat.pow_succ]
  have hmul : 1000 * (2 ^ n * 2) = 2 * (1000 * 2 ^ n) := by ac_rfl
  rw [hmul]
  exact (hmin (1000 * 2 ^ n)).symm

theorem applyResult_error_records_backoff {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs ∧
    (c.applyResult nowMs (.error err) timestampOf).failureCount = c.failureCount + 1 := by
  simp [FeedCache.applyResult]

theorem applyResult_ok_resets_backoff {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).lastError = none ∧
    (c.applyResult nowMs (.ok value) timestampOf).failureCount = 0 ∧
    (c.applyResult nowMs (.ok value) timestampOf).lastFailureMonoMs = none := by
  simp [FeedCache.applyResult]

theorem needsRefresh_false_iff_fresh {α : Type} (c : FeedCache α)
    (nowMs : Nat) (ttlMs : Nat) (hno : c.lastError = none) :
    c.needsRefresh nowMs ttlMs = false ↔
      ∃ (value : α) (ms : Nat), c.lastGood = some value ∧
        c.lastSuccessMonoMs = some ms ∧ ms ≤ nowMs ∧ nowMs - ms < ttlMs := by
  cases hg : c.lastGood <;> cases hm : c.lastSuccessMonoMs <;>
    simp [FeedCache.needsRefresh, hno, hg, hm, Nat.not_lt, Nat.not_le]

theorem needsRefresh_error_iff_deadline {α : Type} (c : FeedCache α)
    (nowMs : Nat) (ttlMs : Nat) (e : String) (failMs n : Nat)
    (herr : c.lastError = some e) (hfail : c.lastFailureMonoMs = some failMs)
    (hcount : c.failureCount = n) :
    c.needsRefresh nowMs ttlMs = true ↔ failMs + backoffMs n ≤ nowMs := by
  simp [FeedCache.needsRefresh, herr, hfail, hcount]

theorem needsRefresh_error_false_before_deadline {α : Type} (c : FeedCache α)
    (nowMs : Nat) (ttlMs : Nat) (e : String) (failMs n : Nat)
    (herr : c.lastError = some e) (hfail : c.lastFailureMonoMs = some failMs)
    (hcount : c.failureCount = n) (hlt : nowMs < failMs + backoffMs n) :
    c.needsRefresh nowMs ttlMs = false := by
  have hnot : ¬ (failMs + backoffMs n ≤ nowMs) := by omega
  simp [FeedCache.needsRefresh, herr, hfail, hcount, hnot]

theorem needsRefresh_error_true_at_deadline {α : Type} (c : FeedCache α)
    (ttlMs : Nat) (e : String) (failMs n : Nat)
    (herr : c.lastError = some e) (hfail : c.lastFailureMonoMs = some failMs)
    (hcount : c.failureCount = n) :
    c.needsRefresh (failMs + backoffMs n) ttlMs = true := by
  simp [FeedCache.needsRefresh, herr, hfail, hcount]

theorem applyResult_error_not_immediate {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String)
    (ttlMs : Nat) :
    (c.applyResult nowMs (.error err) timestampOf).needsRefresh nowMs ttlMs = false := by
  have hnot : ¬ (nowMs + backoffMs (c.failureCount + 1) ≤ nowMs) := by
    have hb := (backoffMs_bounds (c.failureCount + 1)).1
    omega
  simp [FeedCache.applyResult, FeedCache.needsRefresh, hnot]

theorem applyResult_error_empty_backoff_1000 {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String)
    (checkMs ttlMs : Nat) (_hempty : c.lastGood = none) (hcount : c.failureCount = 0) :
    (c.applyResult nowMs (.error err) timestampOf).needsRefresh checkMs ttlMs = true ↔
      nowMs + 1000 ≤ checkMs := by
  simp [FeedCache.applyResult, FeedCache.needsRefresh, hcount, backoffMs]

theorem applyResult_error_twice_doubles {α : Type} (c : FeedCache α)
    (t1 t2 : Nat) (e1 e2 : String) (timestampOf : α → String) :
    let c2 := (c.applyResult t1 (.error e1) timestampOf).applyResult t2 (.error e2) timestampOf
    c2.failureCount = c.failureCount + 2 ∧
    c2.lastFailureMonoMs = some t2 ∧
    ∀ checkMs ttlMs, c2.needsRefresh checkMs ttlMs = true ↔
      t2 + backoffMs (c.failureCount + 2) ≤ checkMs := by
  let c2 := (c.applyResult t1 (.error e1) timestampOf).applyResult t2 (.error e2) timestampOf
  change c2.failureCount = c.failureCount + 2 ∧
    c2.lastFailureMonoMs = some t2 ∧
    ∀ checkMs ttlMs, c2.needsRefresh checkMs ttlMs = true ↔
      t2 + backoffMs (c.failureCount + 2) ≤ checkMs
  have hcount : c2.failureCount = c.failureCount + 2 := by
    simp [c2, FeedCache.applyResult]
  have hfail : c2.lastFailureMonoMs = some t2 := by
    simp [c2, FeedCache.applyResult]
  have herr : c2.lastError = some e2 := by
    simp [c2, FeedCache.applyResult]
  refine ⟨hcount, hfail, ?_⟩
  intro checkMs ttlMs
  exact needsRefresh_error_iff_deadline c2 checkMs ttlMs e2 t2 (c.failureCount + 2)
    herr hfail hcount

theorem applyResult_ok_after_failure_clears_backoff {α : Type} (c : FeedCache α)
    (t1 nowMs : Nat) (err : String) (value : α) (timestampOf : α → String) :
    let c' := (c.applyResult t1 (.error err) timestampOf).applyResult nowMs (.ok value) timestampOf
    c'.lastError = none ∧ c'.failureCount = 0 ∧ c'.lastFailureMonoMs = none ∧
    ∀ checkMs ttlMs, c'.needsRefresh checkMs ttlMs = false ↔
      nowMs ≤ checkMs ∧ checkMs - nowMs < ttlMs := by
  let c' := (c.applyResult t1 (.error err) timestampOf).applyResult nowMs (.ok value) timestampOf
  change c'.lastError = none ∧ c'.failureCount = 0 ∧ c'.lastFailureMonoMs = none ∧
    ∀ checkMs ttlMs, c'.needsRefresh checkMs ttlMs = false ↔
      nowMs ≤ checkMs ∧ checkMs - nowMs < ttlMs
  have h1 : c'.lastError = none := by simp [c', FeedCache.applyResult]
  have h2 : c'.failureCount = 0 := by simp [c', FeedCache.applyResult]
  have h3 : c'.lastFailureMonoMs = none := by simp [c', FeedCache.applyResult]
  refine ⟨h1, h2, h3, ?_⟩
  intro checkMs ttlMs
  have hiff := needsRefresh_false_iff_fresh c' checkMs ttlMs h1
  rw [hiff]
  constructor
  · rintro ⟨v, ms, hv, hms, hle, hsub⟩
    simp [c', FeedCache.applyResult] at hv hms
    subst v
    subst ms
    exact ⟨hle, hsub⟩
  · rintro ⟨hle, hsub⟩
    exact ⟨value, nowMs, by simp [c', FeedCache.applyResult],
      by simp [c', FeedCache.applyResult], hle, hsub⟩

theorem resolveFeed_guard_force_bypasses_backoff {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (forceRefresh : Bool) (hforce : forceRefresh = true) :
    (!forceRefresh && !cache.needsRefresh nowMs ttlMs) = false := by
  simp [hforce]

theorem resolveFeed_guard_backoff_blocks {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (e : String) (failMs n : Nat)
    (herr : cache.lastError = some e) (hfail : cache.lastFailureMonoMs = some failMs)
    (hcount : cache.failureCount = n)
    (hbefore : nowMs < failMs + backoffMs n) :
    (!false && !cache.needsRefresh nowMs ttlMs) = true := by
  have hfalse : cache.needsRefresh nowMs ttlMs = false :=
    needsRefresh_error_false_before_deadline cache nowMs ttlMs e failMs n
      herr hfail hcount hbefore
  simp [hfalse]

theorem staleMaxAgeMs_eq : staleMaxAgeMs = 60000 := rfl

theorem toStateAt_stale_aged_suppressed {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (ms : Nat) (e : String)
    (hgood : c.lastGood = some value) (herr : c.lastError = some e)
    (hms : c.lastSuccessMonoMs = some ms) (hage : ms + staleMaxAgeMs ≤ nowMs) :
    (c.toStateAt nowMs).status = .unavailable ∧
    (c.toStateAt nowMs).data = none ∧
    (c.toStateAt nowMs).lastSuccessAt = c.lastSuccessAt ∧
    (c.toStateAt nowMs).error = some e := by
  simp [FeedCache.toStateAt, hgood, herr, hms, hage]

theorem toStateAt_stale_exact_boundary_suppressed {α : Type} (c : FeedCache α)
    (value : α) (ms : Nat) (e : String)
    (hgood : c.lastGood = some value) (herr : c.lastError = some e)
    (hms : c.lastSuccessMonoMs = some ms) :
    (c.toStateAt (ms + 60000)).status = .unavailable ∧
    (c.toStateAt (ms + 60000)).data = none := by
  have h := toStateAt_stale_aged_suppressed c (ms + 60000) value ms e hgood herr hms
    (by rw [staleMaxAgeMs_eq]; omega)
  exact ⟨h.1, h.2.1⟩

theorem toStateAt_stale_recent_preserved {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (ms : Nat) (e : String)
    (hgood : c.lastGood = some value) (herr : c.lastError = some e)
    (hms : c.lastSuccessMonoMs = some ms) (hlt : nowMs < ms + staleMaxAgeMs) :
    (c.toStateAt nowMs).status = .stale ∧
    (c.toStateAt nowMs).data = some value ∧
    (c.toStateAt nowMs).lastSuccessAt = c.lastSuccessAt ∧
    (c.toStateAt nowMs).error = some e := by
  have hnot : ¬ (ms + staleMaxAgeMs ≤ nowMs) := by omega
  simp [FeedCache.toStateAt, hgood, herr, hms, hnot]

theorem toStateAt_no_good_unavailable {α : Type} (c : FeedCache α)
    (nowMs : Nat) (hgood : c.lastGood = none) :
    (c.toStateAt nowMs).status = .unavailable ∧ (c.toStateAt nowMs).data = none := by
  cases herr : c.lastError <;> simp [FeedCache.toStateAt, hgood, herr]

theorem toStateAt_no_error_fresh {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (hno : c.lastError = none)
    (hgood : c.lastGood = some value) :
    (c.toStateAt nowMs).status = .fresh ∧
    (c.toStateAt nowMs).data = some value ∧
    (c.toStateAt nowMs).lastSuccessAt = c.lastSuccessAt ∧
    (c.toStateAt nowMs).error = none := by
  simp [FeedCache.toStateAt, hno, hgood]

theorem toStateAt_is_pure_cache_retained {α : Type} (c : FeedCache α)
    (nowMs : Nat) (value : α) (ms : Nat) (e : String)
    (hgood : c.lastGood = some value) (herr : c.lastError = some e)
    (hms : c.lastSuccessMonoMs = some ms) (hage : ms + staleMaxAgeMs ≤ nowMs) :
    (c.toStateAt nowMs).status = .unavailable ∧ c.lastGood = some value ∧
    c.lastSuccessAt = c.lastSuccessAt ∧ c.lastSuccessMonoMs = some ms ∧
    c.lastError = some e := by
  have h := toStateAt_stale_aged_suppressed c nowMs value ms e hgood herr hms hage
  exact ⟨h.1, hgood, rfl, hms, herr⟩

theorem applyResult_error_aged_suppression {α : Type} (c : FeedCache α)
    (nowMs : Nat) (err : String) (timestampOf : α → String)
    (value : α) (ms : Nat) (hgood : c.lastGood = some value)
    (hms : c.lastSuccessMonoMs = some ms) (hage : ms + staleMaxAgeMs ≤ nowMs) :
    let c' := c.applyResult nowMs (.error err) timestampOf
    c'.lastGood = some value ∧ c'.lastSuccessAt = c.lastSuccessAt ∧
    c'.lastSuccessMonoMs = some ms ∧ c'.lastError = some err ∧
    (c'.toStateAt nowMs).status = .unavailable ∧ (c'.toStateAt nowMs).data = none := by
  let c' := c.applyResult nowMs (.error err) timestampOf
  have hpres := applyResult_error_preserves c nowMs err timestampOf
  have hgood' : c'.lastGood = some value := by simpa [c'] using hpres.1.trans hgood
  have htime' : c'.lastSuccessAt = c.lastSuccessAt := by simpa [c'] using hpres.2.1
  have hmono' : c'.lastSuccessMonoMs = some ms := by simpa [c'] using hpres.2.2.1.trans hms
  have herr' : c'.lastError = some err := by simpa [c'] using hpres.2.2.2
  have hsup := toStateAt_stale_aged_suppressed c' nowMs value ms err hgood' herr' hmono' hage
  exact ⟨hgood', htime', hmono', herr', hsup.1, hsup.2.1⟩

theorem resolveFeed_guard_backoff_blocks_with_aged_stale {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (e : String) (failMs n : Nat) (value : α) (ms : Nat)
    (herr : cache.lastError = some e) (hfail : cache.lastFailureMonoMs = some failMs)
    (hcount : cache.failureCount = n) (hbefore : nowMs < failMs + backoffMs n)
    (hgood : cache.lastGood = some value) (hms : cache.lastSuccessMonoMs = some ms)
    (hage : ms + staleMaxAgeMs ≤ nowMs) :
    (!false && !cache.needsRefresh nowMs ttlMs) = true ∧
    (cache.toStateAt nowMs).status = .unavailable ∧ (cache.toStateAt nowMs).data = none := by
  have hguard := resolveFeed_guard_backoff_blocks cache nowMs ttlMs e failMs n
    herr hfail hcount hbefore
  have hsup := toStateAt_stale_aged_suppressed cache nowMs value ms e hgood herr hms hage
  exact ⟨hguard, hsup.1, hsup.2.1⟩

theorem toStateAt_force_refresh_independent {α : Type} (c : FeedCache α)
    (nowMs _ttlMs : Nat) (value : α) (ms : Nat) (e : String)
    (hgood : c.lastGood = some value) (herr : c.lastError = some e)
    (hms : c.lastSuccessMonoMs = some ms) (hage : ms + staleMaxAgeMs ≤ nowMs) :
    (c.toStateAt nowMs).status = .unavailable ∧
    (if true then c.toStateAt nowMs else c.toStateAt nowMs).data = none ∧
    (if false then c.toStateAt nowMs else c.toStateAt nowMs).data = none := by
  have hsup := toStateAt_stale_aged_suppressed c nowMs value ms e hgood herr hms hage
  exact ⟨hsup.1, hsup.2.1, hsup.2.1⟩

theorem applyResult_ok_sets_commit {α : Type} (c : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String) :
    (c.applyResult nowMs (.ok value) timestampOf).lastCommitMonoMs = some nowMs := by
  simp [FeedCache.applyResult]

theorem applyResult_error_sets_commit {α : Type} (c : FeedCache α) (nowMs : Nat)
    (err : String) (timestampOf : α → String) :
    (c.applyResult nowMs (.error err) timestampOf).lastCommitMonoMs = some nowMs := by
  simp [FeedCache.applyResult]

theorem commitIfNewer_rejects_older_strict {α : Type} (c : FeedCache α)
    (nowMs prev : Nat) (result : Except String α) (timestampOf : α → String)
    (hprev : c.lastCommitMonoMs = some prev) (hold : nowMs < prev) :
    c.commitIfNewer nowMs result timestampOf = c := by
  simp [FeedCache.commitIfNewer, hprev, hold]

theorem commitIfNewer_rejects_older_preserves_fields {α : Type} (c : FeedCache α)
    (nowMs prev : Nat) (result : Except String α) (timestampOf : α → String)
    (hprev : c.lastCommitMonoMs = some prev) (hold : nowMs < prev) :
    let c' := c.commitIfNewer nowMs result timestampOf
    c'.lastGood = c.lastGood ∧ c'.lastSuccessAt = c.lastSuccessAt ∧
    c'.lastSuccessMonoMs = c.lastSuccessMonoMs ∧ c'.lastError = c.lastError ∧
    c'.failureCount = c.failureCount ∧ c'.lastFailureMonoMs = c.lastFailureMonoMs ∧
    c'.lastCommitMonoMs = c.lastCommitMonoMs := by
  have h := commitIfNewer_rejects_older_strict c nowMs prev result timestampOf hprev hold
  simp [h]

theorem commitIfNewer_accepts_newer_or_equal {α : Type} (c : FeedCache α)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : c.lastCommitMonoMs = none ∨
      ∃ prev, c.lastCommitMonoMs = some prev ∧ prev ≤ nowMs) :
    c.commitIfNewer nowMs result timestampOf = c.applyResult nowMs result timestampOf := by
  rcases h with hnone | ⟨prev, hprev, hle⟩
  · simp [FeedCache.commitIfNewer, hnone]
  · have hnot : ¬ nowMs < prev := by omega
    simp [FeedCache.commitIfNewer, hprev, hnot]

theorem commitIfNewer_commit_monotone {α : Type} (c : FeedCache α) (nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) :
    match c.lastCommitMonoMs with
    | none => True
    | some p =>
        match (c.commitIfNewer nowMs result timestampOf).lastCommitMonoMs with
        | some q => p ≤ q
        | none => False := by
  cases h : c.lastCommitMonoMs with
  | none => trivial
  | some p =>
      by_cases hlt : nowMs < p
      · simp [FeedCache.commitIfNewer, h, hlt]
      · have hle : p ≤ nowMs := by omega
        have hc : (c.commitIfNewer nowMs result timestampOf).lastCommitMonoMs =
            some nowMs := by
          cases result <;> simp [FeedCache.commitIfNewer, h, hlt, FeedCache.applyResult]
        simp [hc, hle]

theorem commitIfNewer_ok_commit {α : Type} (c : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String)
    (h : c.lastCommitMonoMs = none ∨
      ∃ prev, c.lastCommitMonoMs = some prev ∧ prev ≤ nowMs) :
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastGood = some value ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastSuccessMonoMs = some nowMs ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastCommitMonoMs = some nowMs ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastError = none ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).failureCount = 0 ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastFailureMonoMs = none := by
  have hc : c.commitIfNewer nowMs (.ok value) timestampOf =
      c.applyResult nowMs (.ok value) timestampOf :=
    commitIfNewer_accepts_newer_or_equal c nowMs (.ok value) timestampOf h
  rw [hc]
  simp [FeedCache.applyResult]

theorem commitIfNewer_error_commit {α : Type} (c : FeedCache α) (nowMs : Nat)
    (err : String) (timestampOf : α → String)
    (h : c.lastCommitMonoMs = none ∨
      ∃ prev, c.lastCommitMonoMs = some prev ∧ prev ≤ nowMs) :
    (c.commitIfNewer nowMs (.error err) timestampOf).lastError = some err ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastCommitMonoMs = some nowMs ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastFailureMonoMs = some nowMs ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).failureCount = c.failureCount + 1 ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastSuccessAt = c.lastSuccessAt ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastSuccessMonoMs = c.lastSuccessMonoMs := by
  have hc : c.commitIfNewer nowMs (.error err) timestampOf =
      c.applyResult nowMs (.error err) timestampOf :=
    commitIfNewer_accepts_newer_or_equal c nowMs (.error err) timestampOf h
  rw [hc]
  simp [FeedCache.applyResult]

theorem commitIfNewer_older_error_does_not_overwrite_newer {α : Type}
    (c : FeedCache α) (nowMs prev : Nat) (err : String)
    (timestampOf : α → String) (hprev : c.lastCommitMonoMs = some prev)
    (hold : nowMs < prev) :
    (c.commitIfNewer nowMs (.error err) timestampOf).lastGood = c.lastGood ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastSuccessAt = c.lastSuccessAt ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastSuccessMonoMs = c.lastSuccessMonoMs ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastError = c.lastError ∧
    (c.commitIfNewer nowMs (.error err) timestampOf).lastCommitMonoMs = c.lastCommitMonoMs := by
  have h := commitIfNewer_rejects_older_strict c nowMs prev (.error err)
    timestampOf hprev hold
  simp [h]

theorem commitIfNewer_older_ok_does_not_overwrite_newer {α : Type}
    (c : FeedCache α) (nowMs prev : Nat) (value : α)
    (timestampOf : α → String) (hprev : c.lastCommitMonoMs = some prev)
    (hold : nowMs < prev) :
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastGood = c.lastGood ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastSuccessMonoMs = c.lastSuccessMonoMs ∧
    (c.commitIfNewer nowMs (.ok value) timestampOf).lastCommitMonoMs = c.lastCommitMonoMs := by
  have h := commitIfNewer_rejects_older_strict c nowMs prev (.ok value)
    timestampOf hprev hold
  simp [h]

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

/-- Resolve one feed through a shared cache reference. Fetches happen without
holding the reference across the fetch, so overlapping callers may fetch
concurrently. Completion commits atomically only if its observed `now` is not
older than the latest committed outcome; late older completions leave the cache
unchanged and return the winning committed state. -/
def resolveShared {α : Type} (ref : IO.Ref (FeedCache α)) (ttlMs : Nat)
    (forceRefresh : Bool) (now : IO Nat) (fetch : IO (Except String α))
    (timestampOf : α → String) : IO (FeedState α) := do
  let nowMs ← now
  let cache ← ref.get
  if !forceRefresh && !cache.needsRefresh nowMs ttlMs then
    pure (cache.toStateAt nowMs)
  else
    let result ← fetch
    let committed ← ref.modifyGet fun current =>
      let next := current.commitIfNewer nowMs result timestampOf
      (next, next)
    pure (committed.toStateAt nowMs)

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
