# D1 — Concurrent single-feed resolution

## Scope

Specification-only draft. No implementation changes yet.

Add:

```lean
def Weather.resolveShared {α : Type}
    (cache : IO.Ref (FeedCache α))
    (ttlMs : Nat) (forceRefresh : Bool)
    (now : IO Nat)
    (fetch : IO (Except String α))
    (timestampOf : α → String)
    : IO (FeedState α)
```

`resolveFeed` keeps its existing signature and observable behavior (TTL, force
refresh, stale age suppression, failure backoff, and error strings). Fetches
may overlap; an older request finishing later must never overwrite a newer
committed result.

## Planned design

`FeedCache α` gains two internal ordering fields with defaults:

```lean
nextTicket      : Nat := 1   -- next ticket to hand out
committedTicket : Nat := 0   -- highest ticket whose result was committed
```

Old fields and their defaults are unchanged. `resolveFeed` remains sequential
and may keep its existing semantics; the new fields are preserved by
`applyResult` and do not affect `toStateAt`.

`resolveShared` algorithm:

1. Read `nowMs ← now` and snapshot the ref (`cache0 ← cache.get`).
2. If `!forceRefresh && !cache0.needsRefresh nowMs ttlMs`, return
   `cache0.toStateAt nowMs` without fetching.
3. Otherwise reserve a unique ticket atomically from the same `IO.Ref`,
   using `reserveTicket` (increments `nextTicket` and returns the old value).
   Snapshot `cache0` for the fetch base. Do **not** hold any lock across
   `fetch`: all overlapping requests run their fetches concurrently.
4. Run `let result ← fetch`.
5. Atomically commit with `commitResult`: reread the current cache; commit
   `applyResult cache0 nowMs result timestampOf` only if
   `ticket > cache.committedTicket`, setting `committedTicket := ticket` and
   preserving `nextTicket`. Otherwise discard the late result.
6. Return `toStateAt` of the cache state observed after the commit attempt,
   computed at `nowMs` (so a rejected late request reports the newer committed
   cache state, not stale data from its own discarded fetch).

Ticket monotonicity gives the required ordering: if two requests overlap,
whichever started later has a strictly larger ticket, so a late-finishing
older request fails the strict `>` check and cannot overwrite a committed
newer result.

## Proposed pure helpers

```lean
namespace Weather.FeedCache

/-- Reserve a ticket without touching cached feed data or failure state. -/
def reserveTicket {α : Type} (cache : FeedCache α) : FeedCache α × Nat :=
  ( { cache with nextTicket := cache.nextTicket + 1 }
  , cache.nextTicket )

/-- A result may commit only if its ticket is newer than every committed
ticket. Tickets are unique, so `>` and `>=` agree for valid reservations. -/
def canCommit {α : Type} (cache : FeedCache α) (ticket : Nat) : Bool :=
  ticket > cache.committedTicket

/-- Apply an outcome only when permitted by ticket order. A rejected result
leaves every feed field and all ordering metadata unchanged. On commit,
feed fields match `applyResult`, `committedTicket` becomes `ticket`, and
`nextTicket` is preserved. -/
def commitResult {α : Type} (cache : FeedCache α) (ticket : Nat)
    (nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    : FeedCache α :=
  if cache.canCommit ticket then
    let updated := cache.applyResult nowMs result timestampOf
    { updated with committedTicket := ticket, nextTicket := cache.nextTicket }
  else cache

/-- Reference sequential behavior, used only to state preservation lemmas:
same branch choices and state projection as `resolveFeed`. -/
def resolveFeedRef {α : Type} (cache : FeedCache α) (ttlMs : Nat)
    (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) : FeedCache α × FeedState α :=
  let entry :=
    if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
    else cache.applyResult nowMs result timestampOf
  (entry, entry.toStateAt nowMs)

end Weather.FeedCache
```

## Lean theorem statements (to prove in implementation)

```lean
namespace Weather.FeedCache

-- Ordering / no-late-overwrite
theorem commitResult_rejects_older {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    commitResult cache ticket nowMs result timestampOf = cache := by
  sorry

theorem commitResult_accepts_newer {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : cache.committedTicket < ticket) :
    commitResult cache ticket nowMs result timestampOf =
      { cache.applyResult nowMs result timestampOf with
        committedTicket := ticket
        nextTicket := cache.nextTicket } := by
  sorry

theorem committedTicket_monotone {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String) :
    cache.committedTicket ≤
      (commitResult cache ticket nowMs result timestampOf).committedTicket := by
  sorry

theorem rejected_commit_preserves_feed_fields {α : Type} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    let after := commitResult cache ticket nowMs result timestampOf
    after.lastGood = cache.lastGood ∧
    after.lastSuccessAt = cache.lastSuccessAt ∧
    after.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧
    after.lastError = cache.lastError ∧
    after.lastFailureMonoMs = cache.lastFailureMonoMs ∧
    after.failureCount = cache.failureCount := by
  sorry

theorem reserveTicket_monotone {α : Type} (cache : FeedCache α) :
    let (cache', ticket) := reserveTicket cache
    cache.nextTicket = ticket ∧
    cache'.nextTicket = ticket + 1 ∧
    cache'.committedTicket = cache.committedTicket ∧
    cache'.lastGood = cache.lastGood ∧
    cache'.lastError = cache.lastError ∧
    cache'.failureCount = cache.failureCount := by
  sorry

theorem reserveTicket_unique {α : Type} (cache : FeedCache α) :
    let (_, ticket) := reserveTicket cache
    ticket = cache.nextTicket ∧
    (reserveTicket cache).1.nextTicket > ticket := by
  sorry

-- ResolveFeed behavior preservation
theorem resolveFeed_matches_reference {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) :
    (let entry :=
       if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
       else cache.applyResult nowMs result timestampOf
     (entry, entry.toStateAt nowMs)) =
    resolveFeedRef cache ttlMs forceRefresh nowMs result timestampOf := by
  sorry

theorem resolveFeed_fresh_skips_fetch {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) :
    (!forceRefresh && !cache.needsRefresh nowMs ttlMs) = true →
    (let entry := cache
     (entry, entry.toStateAt nowMs)) =
    resolveFeedRef cache ttlMs forceRefresh nowMs arbitrary
      (fun _ => "") := by
  sorry

-- TTL, force, stale age, backoff (specification lemmas)
theorem fresh_without_force_serves_cache {α : Type} (cache : FeedCache α)
    (ttlMs nowMs : Nat) (h : !cache.needsRefresh nowMs ttlMs = true) :
    cache.toStateAt nowMs = cache.toState := by
  -- follows from staleSuppressed false when TTL-fresh; prove with stale age
  sorry

theorem force_refresh_always_uses_fetch_result {α : Type} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) (h : forceRefresh = true) :
    (if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
     else cache.applyResult nowMs result timestampOf) =
    cache.applyResult nowMs result timestampOf := by
  sorry

theorem stale_suppressed_iff {α : Type} (cache : FeedCache α) (nowMs : Nat) :
    cache.staleSuppressed nowMs = true ↔
      ∃ value err successMs,
        cache.lastGood = some value ∧
        cache.lastError = some err ∧
        cache.lastSuccessMonoMs = some successMs ∧
        nowMs ≥ successMs ∧ nowMs - successMs ≥ maxStaleAgeMs := by
  sorry

theorem stale_suppression_hides_data_keeps_cache {α : Type} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).data = none ∧
    (cache.toStateAt nowMs).status = .unavailable ∧
    cache.lastGood ≠ none := by
  sorry

theorem backoff_unmet_blocks_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hBackoff : nowMs < failMs ∨
      nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = false := by
  sorry

theorem backoff_reached_allows_refresh {α : Type} (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs ≥ backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = true := by
  sorry

-- Shared-resolution protocol invariants (to instantiate over IO histories)
theorem shared_late_older_cannot_overwrite {α : Type}
    (cache : FeedCache α) (tNewer tOlder nowNewer nowOlder : Nat)
    (rNewer rOlder : Except String α) (timestampOf : α → String)
    (hOrder : tOlder < tNewer) :
    let afterNewer := commitResult cache tNewer nowNewer rNewer timestampOf
    commitResult afterNewer tOlder nowOlder rOlder timestampOf = afterNewer := by
  sorry

theorem shared_commit_order_independent {α : Type}
    (cache : FeedCache α) (t1 t2 now1 now2 : Nat)
    (r1 r2 : Except String α) (timestampOf : α → String)
    (hNe : t1 ≠ t2) :
    let a := commitResult (commitResult cache t1 now1 r1 timestampOf)
        t2 now2 r2 timestampOf
    let b := commitResult (commitResult cache t2 now2 r2 timestampOf)
        t1 now1 r1 timestampOf
    (if t2 < t1 then a = b ∧
       a.committedTicket = t1
     else a = b ∧
       a.committedTicket = t2) ∧
    a.lastGood = b.lastGood ∧
    a.lastSuccessMonoMs = b.lastSuccessMonoMs ∧
    a.lastFailureMonoMs = b.lastFailureMonoMs ∧
    a.failureCount = b.failureCount := by
  sorry

end Weather.FeedCache
```

## Verification plan (after implementation)

- Build with `lake build`.
- Add tests for: overlapping newer/older fetch completion orders, failure
  backoff unchanged for rejected late failures, force refresh, TTL reuse,
  stale suppression at 60000ms, and unchanged `resolveFeed` outputs.
