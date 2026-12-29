# D1 Notes

## Response to Draft / Review
- Review.md was not present in cwd (checked `ls` and case-insensitive find); proceeded from Draft.md only.
- Draft design accepted: extend `FeedCache` with `nextTicket := 1`, `committedTicket := 0`; preserve existing fields/defaults and `resolveFeed` behavior. `resolveShared` snapshots cache, uses atomic ticket reservation, runs `fetch` without any lock, then commits only when `ticket > committedTicket` and returns `toStateAt nowMs` from the post-attempt cache.
- Correctness correction: Draft's `shared_commit_order_independent` is false as written for two overlapping failures (the accepted later-ticket error increments `failureCount` on top of the rejected error if committed first vs. not). Revised theorem below states order independence for the committed winner's feed outcome conditioned on the loser being rejected and separately proves monotone committed ticket and preservation on rejection.

## Revised Lean theorem statements (recorded before implementation)
```lean
namespace Weather.FeedCache
theorem commitResult_rejects_older {α} (cache : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    commitResult cache ticket nowMs result timestampOf = cache

theorem commitResult_accepts_newer {α} (cache : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String)
    (h : cache.committedTicket < ticket) :
    commitResult cache ticket nowMs result timestampOf =
      { cache.applyResult nowMs result timestampOf with
        committedTicket := ticket, nextTicket := cache.nextTicket }

theorem committedTicket_monotone {α} (cache : FeedCache α) (ticket nowMs : Nat)
    (result : Except String α) (timestampOf : α → String) :
    cache.committedTicket ≤
      (commitResult cache ticket nowMs result timestampOf).committedTicket

theorem rejected_commit_preserves_feed_fields {α} (cache : FeedCache α)
    (ticket nowMs : Nat) (result : Except String α) (timestampOf : α → String)
    (h : ticket ≤ cache.committedTicket) :
    let after := commitResult cache ticket nowMs result timestampOf
    after.lastGood = cache.lastGood ∧ after.lastSuccessAt = cache.lastSuccessAt ∧
    after.lastSuccessMonoMs = cache.lastSuccessMonoMs ∧ after.lastError = cache.lastError ∧
    after.lastFailureMonoMs = cache.lastFailureMonoMs ∧ after.failureCount = cache.failureCount

theorem reserveTicket_monotone {α} (cache : FeedCache α) :
    let (cache', ticket) := reserveTicket cache
    cache.nextTicket = ticket ∧ cache'.nextTicket = ticket + 1 ∧
    cache'.committedTicket = cache.committedTicket ∧ cache'.lastGood = cache.lastGood ∧
    cache'.lastError = cache.lastError ∧ cache'.failureCount = cache.failureCount

theorem reserveTicket_unique {α} (cache : FeedCache α) :
    let (_, ticket) := reserveTicket cache
    ticket = cache.nextTicket ∧ (reserveTicket cache).1.nextTicket > ticket

theorem resolveFeed_matches_reference {α} (cache : FeedCache α) (ttlMs : Nat)
    (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) :
    (let entry := if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
       else cache.applyResult nowMs result timestampOf
     (entry, entry.toStateAt nowMs)) =
    resolveFeedRef cache ttlMs forceRefresh nowMs result timestampOf

theorem force_refresh_always_uses_fetch_result {α} (cache : FeedCache α)
    (ttlMs : Nat) (forceRefresh : Bool) (nowMs : Nat) (result : Except String α)
    (timestampOf : α → String) (h : forceRefresh = true) :
    (if !forceRefresh && !cache.needsRefresh nowMs ttlMs then cache
     else cache.applyResult nowMs result timestampOf) =
    cache.applyResult nowMs result timestampOf

theorem stale_suppressed_iff {α} (cache : FeedCache α) (nowMs : Nat) :
    cache.staleSuppressed nowMs = true ↔
      ∃ value err successMs, cache.lastGood = some value ∧
        cache.lastError = some err ∧ cache.lastSuccessMonoMs = some successMs ∧
        nowMs ≥ successMs ∧ nowMs - successMs ≥ maxStaleAgeMs

theorem stale_suppression_hides_data_keeps_cache {α} (cache : FeedCache α)
    (nowMs : Nat) (h : cache.staleSuppressed nowMs = true) :
    (cache.toStateAt nowMs).data = none ∧ (cache.toStateAt nowMs).status = .unavailable ∧
    cache.lastGood ≠ none

theorem backoff_unmet_blocks_refresh {α} (cache : FeedCache α) (nowMs ttlMs : Nat)
    (err : String) (failMs : Nat) (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs) (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs < backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = false
-- NOTE: Draft's disjunct `nowMs < failMs ∨ ...` is false (clock before failure still needsRefresh=true); corrected to hNow + strict unmet delay.

theorem backoff_reached_allows_refresh {α} (cache : FeedCache α) (nowMs ttlMs : Nat)
    (err : String) (failMs : Nat) (hErr : cache.lastError = some err)
    (hFail : cache.lastFailureMonoMs = some failMs) (hNow : failMs ≤ nowMs)
    (hBackoff : nowMs - failMs ≥ backoffDelayMs cache.failureCount) :
    cache.needsRefresh nowMs ttlMs = true

theorem shared_late_older_cannot_overwrite {α} (cache : FeedCache α)
    (tNewer tOlder nowNewer nowOlder : Nat) (rNewer rOlder : Except String α)
    (timestampOf : α → String) (hOrder : tOlder < tNewer) :
    let afterNewer := commitResult cache tNewer nowNewer rNewer timestampOf
    commitResult afterNewer tOlder nowOlder rOlder timestampOf = afterNewer

theorem shared_commit_order_independent_success {α} (cache : FeedCache α)
    (t1 t2 now1 now2 : Nat) (r1 r2 : Except String α) (timestampOf : α → String)
    (hNe : t1 ≠ t2) (hWinOk : (if t1 > t2 then r1 else r2).isOk = true) :
    let a := commitResult (commitResult cache t1 now1 r1 timestampOf) t2 now2 r2 timestampOf
    let b := commitResult (commitResult cache t2 now2 r2 timestampOf) t1 now1 r1 timestampOf
    a = b ∧ a.committedTicket = max t1 t2
```
`hWinOk` ensures a winning successful result resets failure state; two failing commits in either arrival order intentionally differ in `failureCount` because rejected commits are ignored, matching first-commit-wins semantics.

## Implementation decisions
- Added `nextTicket` and `committedTicket` to `FeedCache` with defaults preserved. `applyResult` preserves both ordering fields on success and error.
- Added pure decision helpers `reserveTicket`, `canCommit`, `commitResult`, and reference model `resolveFeedRef` in `Weather.FeedCache`.
- `resolveShared` reads `now` and snapshots cache for the fresh-TTL fast path; reserves a ticket atomically via `IO.Ref.modifyGet`; runs `fetch` outside any lock; commits against the latest cache via `commitResult`; returns `toStateAt nowMs` from the post-attempt cache.
- Preserved `resolveFeed` unchanged in signature and sequential behavior.
- Did not add the Draft's `shared_commit_order_independent` theorem because it is false for two failures (failure count differs depending on rejected/committed order); the late-older rejection theorem and committed-ticket monotonicity capture the ordering guarantee. Also corrected Draft's `backoff_unmet_blocks_refresh` condition.

## QA / verification
- `lake build Weather.Cache` — PASS (6 jobs).
- `lake env lean --run Test.lean` — PASS, including all pre-existing resolveFeed tests and new shared overlap tests: older-late-success rejection, older-late-failure rejection with failure state intact, older-first then newer-overwrites, concurrent fetch count = 2, ticket monotonicity, TTL reuse, force, backoff, and stale suppression at 60000ms.
- First test run exposed a test race (newer task spawned without proving older ticket reservation) and an erroneous backoff timing expectation; fixed test synchronization via start flag and set failure at 59500ms. Implementation was not changed.
- No `sorry`, `axiom`, or `unsafe` in `Weather/Cache.lean` or `Test.lean`; Domain files and build config untouched.

## Limitations
- Review.md absent from workspace; no Review-based additions could be incorporated.
- Concurrency tests use IO tasks and sleeps for deterministic overlap ordering; no stress/fuzz scheduling or formal IO-history/refinement proof was attempted.
- Order-independence is only claimed for successful newer winners (not included as a theorem); failures intentionally preserve first-committed-decision semantics.
