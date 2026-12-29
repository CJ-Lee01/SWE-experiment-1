# Review — concurrent `Weather.resolveShared` vs `Weather/Cache.lean`

Checked against `Weather/Cache.lean` (and `Weather/Domain.lean` for `FeedState`).
Only `Review.md` was written.

## 1. Concrete adversarial schedule (older success, newer failure)

Initial cache: all fields at defaults (`lastGood = none`, `lastError = none`,
`lastSuccessMonoMs = none`, `lastFailureMonoMs = none`, `failureCount = 0`),
`nextTicket = 1`, `committedTicket = 0`. `ttlMs = 1000`, `forceRefresh = true`,
`timestampOf = fun _ => "ts"`, both requests read `nowMs = 100`.

1. Request A snapshots `cache0` (empty), reserves ticket `1`, starts `fetchA`;
   it blocks.
2. Request B snapshots the same `cache0`, reserves ticket `2`.
3. A's fetch returns `.ok vA` first. Commit ticket 1 (`1 > 0`): cache has
   `lastGood = some vA`, `lastSuccessMonoMs = some 100`, `lastError = none`,
   `failureCount = 0`, `committedTicket = 1`. A returns fresh `vA`.
4. B's fetch returns `.error "boom"` second. Commit ticket 2 (`2 > 1`).
   Under the draft's step 5 ("commit `applyResult cache0 ...`") the base is
   the *pre-A snapshot* `cache0`, so the committed cache becomes
   `lastGood = none`, `lastSuccessMonoMs = none`, `lastError = some "boom"`,
   `lastFailureMonoMs = some 100`, `failureCount = 1`, `committedTicket = 2`.
   B returns `unavailable/"boom"`.

Implications:
- `vA` was a successful fetch that committed *before* B's failure, yet the
  newer commit erases `lastGood` because it applies to `cache0` instead of
  the reread current cache. Sequential `resolveFeed` after success then
  failure keeps `lastGood = some vA`, `lastSuccessMonoMs = some 100`, and
  sets only `lastError/lastFailureMonoMs/failureCount` (`Cache.lean` lines
  95–101 use `{ cache with ... }` for errors). So step 5 as written breaks
  stale-fallback/backoff state preservation.
- If B's fetch returns `.ok vB` and A's late `.ok vA` arrives after B
  committed, ticket 1 fails `1 > 2`, so A is rejected and returns B's state.
  The basic "late older result cannot overwrite newer committed result"
  requirement does hold *provided* the commit is truly atomic.

Second concrete schedule (failure then older success): B ticket 2 fails and
commits first; A ticket 1's late success is rejected. That is consistent
with "older finishing late must not overwrite newer", but note the contract
does not say whether a newer *failure* should permanently discard an older
success that never committed; current ticket rule discards it. Clarify as
intended or change policy.

## 2. Atomicity gap in the draft algorithm (critical)

Step 5 says "reread the current cache; commit ... only if
`ticket > cache.committedTicket`". If implemented as `get` then `set`, two
committers can both observe `committedTicket = 0`:

1. A (ticket 1) rereads, sees `committedTicket = 0`, decides it may commit,
   pauses.
2. B (ticket 2) rereads, sees 0, writes B state with `committedTicket = 2`.
3. A resumes and writes its state with `committedTicket = 1`, overwriting B.

That violates the core ordering requirement. The compare-and-write must be a
single atomic `modifyGet`/`atomicModify` on the same `IO.Ref` (check ticket
inside the atomic closure and return the post-attempt cache), never
`get` + pure `commitResult` + `set`. Likewise `reserveTicket` must be one
atomic modify returning the old `nextTicket`; a get/reserve/set split can
hand two requests the same ticket. The proposed pure helpers alone do not
establish any IO-level interleaving property; `shared_late_older_cannot_overwrite`
and `shared_commit_order_independent` only reason about sequential
`commitResult` calls, so they do not cover the actual race above.

Step 6 should derive the returned `FeedState` from the cache value returned
by the same atomic commit operation (linearization point), not from a
separate read that another commit can change in between.

## 3. `applyResult` silently resets the new ordering fields (critical)

`Weather/Cache.lean` `applyResult` `.ok` branch builds a fresh record
literal:

```lean
{ lastGood := some value, lastSuccessAt := ..., lastSuccessMonoMs := some nowMs,
  lastError := none, lastFailureMonoMs := none, failureCount := 0 }
```

Adding `nextTicket : Nat := 1` and `committedTicket : Nat := 0` leaves that
literal compiling, with defaults, so every successful `applyResult` resets
`nextTicket` to 1 and `committedTicket` to 0. Consequences:

- `resolveFeed` (which calls `cache.applyResult nowMs result timestampOf`)
  would reset ticket metadata on every success. A cache shared with
  `resolveShared` could then reissue ticket 1 and let a stale request pass
  `1 > 0`.
- The draft's claim "the new fields are preserved by `applyResult`" is false
  for the current `.ok` branch; `commitResult` patches `nextTicket` and
  `committedTicket` only after calling `applyResult`, so only `commitResult`
  appears safe, not `applyResult` itself.
- Fix: change the `.ok` branch to `{ cache with lastGood := ..., ... }` (or
  explicitly carry `nextTicket := cache.nextTicket,
  committedTicket := cache.committedTicket`). Ensure `resolveFeed` preserves
  both fields. Also re-check any tests/deriving expecting `Repr` of
  `FeedCache`; `FeedCache` only derives `Repr` (no `BEq`), and existing
  `Test.lean` checks fields individually, so adding fields is otherwise
  source-compatible.

## 4. Commit base must be the reread current cache

`commitResult` should be called with the *current* cache read atomically in
the commit step and should apply

```lean
current.applyResult nowMs result timestampOf
```

so that earlier committed successes (and failure/backoff fields) are carried
forward while the ticket check orders the newly fetched outcome. Passing
`cache0` (step 5) loses state as shown in §1. If full overwrite from the
fetch-start snapshot is deliberate, that contradicts the stated preservation
of `resolveFeed` semantics and should be removed from the spec.

## 5. Contract/theorem issues found in Draft.md against Cache.lean

- **False theorem `fresh_without_force_serves_cache`.**
  States `!cache.needsRefresh nowMs ttlMs = true → toStateAt nowMs = toState`.
  Counterexample from `Cache.lean`: `lastGood = some v`,
  `lastSuccessMonoMs = some 0`, `lastError = some e`,
  `lastFailureMonoMs = some 100000`, `failureCount = 1`, `nowMs = 100000`,
  `ttlMs = 1000`. `needsRefresh`: error branch checks
  `nowMs < failMs || nowMs - failMs >= backoffDelayMs 1` = `false || 0 >= 1000`
  = `false`, so `!needsRefresh = true`. But `staleSuppressed` =
  `100000 >= 0 && 100000 - 0 >= 60000` = `true`, so `toStateAt` returns
  `status = .unavailable, data = none`, whereas `toState` returns
  `.stale, data = some v`. The theorem is unprovable as stated. TTL freshness
  and stale suppression are independent; only under `lastError = none` and a
  fresh success timestamp do they align. Restate with a hypothesis excluding
  `lastError`/stale suppression, or prove the actual `needsRefresh` facts.
- **False theorem `backoff_unmet_blocks_refresh` for clock-backwards case.**
  Its hypothesis includes `nowMs < failMs`, but `Cache.lean` `needsRefresh`
  returns `true` when `nowMs < failMs` (first disjunct of
  `nowMs < failMs || nowMs - failMs >= backoffDelayMs ...`). So
  `needsRefresh = false` does not follow; only the second disjunct
  (`failMs ≤ nowMs` and `nowMs - failMs < backoffDelayMs`) gives `false`.
  Split the hypothesis or state the disjunction accurately.
- **False theorem `shared_commit_order_independent`.**
  With `commitResult` applying to the current cache: take empty cache,
  `t1 = 1`, `t2 = 2`, `r1 = .ok v1`, `r2 = .error "e"`.
  `a = commitResult (commitResult empty 1 ... ok) 2 ... error` yields
  `lastGood = some v1`, `lastError = some "e"`, `failureCount = 1`,
  `committedTicket = 2`.
  `b = commitResult (commitResult empty 2 ... error) 1 ... ok` yields
  `lastGood = none`, `lastError = some "e"`, `failureCount = 1`,
  `committedTicket = 2`. Thus `a = b` and `a.lastGood = b.lastGood` are
  false. Order independence holds only in a weaker sense (the winning ticket
  is `max(t1,t2)`), not for the resulting fields and not when the rejected
  commit's payload differs. Rewrite the theorem to the actual property needed
  (e.g. winning committed ticket is max; or order independence restricted to
  same-result / no-rejected-payload cases), or explicitly choose "newest
  fetch-start snapshot wins wholesale" semantics.
- **`resolveFeed_matches_reference` is vacuous.**
  `resolveFeedRef` duplicates the exact `if` expression from the draft, so
  the equality is by `rfl` and says nothing about actual `IO` `resolveFeed`
  or its interaction with the new fields. Add an IO-level test/lemma (or
  state that this is definitional only) and a lemma that `resolveFeed`
  preserves `nextTicket`/`committedTicket` after fixing `applyResult`.
- **`commitResult_accepts_newer` / `rejected_commit_preserves_feed_fields`**
  are consistent with the pure definition once `applyResult` is fixed to
  preserve ordering fields. Add `nextTicket` preservation to the rejection
  field list and a lemma that `commitResult` never lowers `nextTicket`.
- **`reserveTicket_unique`** only states single-state monotonicity, not
  thread uniqueness; uniqueness needs the atomic `IO.Ref` operation, not the
  pure lemma.

## 6. Preserved-by-contract items checked (OK if fixes above applied)

- `resolveFeed` signature and existing sequential behavior (`Weather/Cache.lean`
  lines 106–117) can stay unchanged; TTL check, `forceRefresh`, stale age
  (60000 inclusive), and failure backoff formulas in `Cache.lean` are
  unchanged by the draft.
- `toStateAt` / `staleSuppressed` are untouched by the new fields.
- `.error` branch of `applyResult` uses `{ cache with ... }`, so it naturally
  preserves new ordering fields; only `.ok` needs the fix.
- Fresh-path `resolveShared` returning `cache0.toStateAt nowMs` is a snapshot
  read and can race with an in-flight fetch; this is acceptable for
  concurrent single-feed resolution but should be documented as the
  linearization point.
- `nowMs` is captured before `fetch`; sequential `resolveFeed` does the same,
  so this matches existing behavior, though slow fetches commit timestamps and
  backoff using fetch-start time.

## 7. Proposed concrete changes to Draft.md

1. State the commit as a single atomic `modifyGet` on `IO.Ref (FeedCache α)`:
   inside the closure, reread current cache; if `ticket > current.committedTicket`
   then `let updated := current.applyResult nowMs result timestampOf` with
   `committedTicket := ticket` and `nextTicket := current.nextTicket`, else
   `current`; return `(updated, updated.toStateAt nowMs)`. Reserve tickets
   with one atomic modify too.
2. Change `applyResult` `.ok` to preserve `nextTicket` and `committedTicket`
   (use `{ cache with ... }`), and add lemmas for it.
3. Change step 5 from `applyResult cache0` to `applyResult current`.
4. Fix or delete the false theorems listed in §5; especially restate
   `shared_commit_order_independent` to the max-ticket property and make
   `fresh_without_force_serves_cache` include the needed
   `lastError = none`/non-suppression hypothesis.
5. Add tests for: the §1 older-success/newer-failure schedule; concurrent
   commit compare-and-set race; `nextTicket`/`committedTicket` preservation
   across `resolveFeed` successes; and atomic rejection of late older results.
