# Draft: Concurrent shared-feed resolution

## Goal

Add `Weather.resolveShared` with signature:

```lean
def resolveShared {α : Type} (cacheRef : IO.Ref (FeedCache α))
    (ttlMs : Nat) (forceRefresh : Bool) (now : IO Nat)
    (fetch : IO (Except String α)) (timestampOf : α → String)
    : IO (FeedState α)
```

It allows overlapping fetches. Each fetch takes a monotonic request ticket from the
shared cache. A finishing fetch may commit only if its ticket is newer than every
already-committed ticket; otherwise the current committed cache state is returned.

## Helpers (Weather/Cache.lean)

```lean
def FeedCache.shouldFetch (cache : FeedCache α) (nowMs ttlMs : Nat)
    (forceRefresh : Bool) : Bool

def FeedCache.acceptsCommit (cache : FeedCache α) (ticket : Nat) : Bool

def FeedCache.commitIfNewer (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) : FeedCache α
```

## Theorem statements (written before implementation)

```lean
theorem shouldFetch_force (cache : FeedCache α) (nowMs ttlMs : Nat) :
    cache.shouldFetch nowMs ttlMs true = true

theorem shouldFetch_fresh_within_ttl (cache : FeedCache α) (nowMs ttlMs : Nat)
    (value : α) (successMs : Nat)
    (hErr : cache.lastError = none)
    (hGood : cache.lastGood = some value)
    (hSuccess : cache.lastSuccessMonoMs = some successMs)
    (hAfter : successMs ≤ nowMs)
    (hWithin : nowMs - successMs < ttlMs) :
    cache.shouldFetch nowMs ttlMs false = false

theorem shouldFetch_fresh_at_ttl (cache : FeedCache α) (nowMs ttlMs : Nat)
    (value : α) (successMs : Nat)
    (hErr : cache.lastError = none)
    (hGood : cache.lastGood = some value)
    (hSuccess : cache.lastSuccessMonoMs = some successMs)
    (hAfter : successMs ≤ nowMs)
    (hExpired : ttlMs ≤ nowMs - successMs) :
    cache.shouldFetch nowMs ttlMs false = true

theorem shouldFetch_backoff_before_deadline (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hAfter : failMs ≤ nowMs)
    (hBefore : nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.shouldFetch nowMs ttlMs false = false

theorem shouldFetch_backoff_at_deadline (cache : FeedCache α)
    (nowMs ttlMs : Nat) (err : String) (failMs : Nat)
    (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs)
    (hAfter : failMs ≤ nowMs)
    (hReached : backoffDelayMs cache.failureCount ≤ nowMs - failMs) :
    cache.shouldFetch nowMs ttlMs false = true

theorem toStateAt_unavailable_of_staleSuppressed (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).status = .unavailable ∧
      (cache.toStateAt nowMs).data = none

theorem toStateAt_eq_toState_of_not_suppressed (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = false) :
    cache.toStateAt nowMs = cache.toState

theorem acceptsCommit_rejects_old (cache : FeedCache α) (ticket : Nat)
    (h : ticket ≤ cache.committedTicket) :
    cache.acceptsCommit ticket = false

theorem acceptsCommit_accepts_newer (cache : FeedCache α) (ticket : Nat)
    (h : cache.committedTicket < ticket) :
    cache.acceptsCommit ticket = true

theorem commitIfNewer_rejects_old (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : current.committedTicket ≥ ticket) :
    current.commitIfNewer ticket nowMs result timestampOf = current

theorem commitIfNewer_committedTicket (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : current.committedTicket < ticket) :
    (current.commitIfNewer ticket nowMs result timestampOf).committedTicket = ticket

theorem commitIfNewer_monotone (current : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) :
    current.committedTicket ≤
      (current.commitIfNewer ticket nowMs result timestampOf).committedTicket

theorem applyResult_ok_clears_failure (cache : FeedCache α) (nowMs : Nat)
    (value : α) (timestampOf : α → String) :
    let next := cache.applyResult nowMs (.ok value) timestampOf
    next.lastError = none ∧ next.lastFailureMonoMs = none ∧
      next.failureCount = 0 ∧ next.lastGood = some value ∧
      next.lastSuccessAt = some (timestampOf value) ∧
      next.lastSuccessMonoMs = some nowMs

theorem applyResult_error_preserves_good (cache : FeedCache α) (nowMs : Nat)
    (err : String) (timestampOf : α → String) :
    let next := cache.applyResult nowMs (.error err) timestampOf
    next.lastGood = cache.lastGood ∧
      next.lastSuccessAt = cache.lastSuccessAt ∧
      next.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧
      next.lastError = some err ∧
      next.lastFailureMonoMs = some nowMs ∧
      next.failureCount = cache.failureCount + 1
```
