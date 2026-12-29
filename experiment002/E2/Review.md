# Review of Draft `Weather.resolveShared`

## First adversarial schedule (written before reading `Weather/Cache.lean`)

Setup: fresh empty cache (`lastGood = none`, `committedRequestId = none`,
`nextRequestId = 0`), TTL expired or `forceRefresh = true` so both requests
decide to fetch. `now` is a monotone counter: request A gets t1, request B gets t2.

Schedule:
1. A atomically plans: sees nothing fresh -> ticket 1, `nextRequestId := 1`,
   snapshot `c0`; leaves atomic section and starts `fetch`.
2. B atomically plans: ticket 2, `nextRequestId := 2`; starts `fetch`.
3. B's fetch finishes **first** with `.ok b`. `commitNow = 100`.
   `ticketIsNewer` (none) = true -> commits B: `lastGood = some b`,
   `lastSuccessAt = timestampOf b`, `lastSuccessMonoMs = 100`,
   `committedRequestId = some 2`. B returns `toStateAt Bcache 100`
   (fresh success).
4. A's fetch now finishes **late** with `.ok a` (or `.error e`). `commitNow = 200`.
   `ticketIsNewer` (committed 2, ticket 1): `2 < 1` is false -> cache unchanged,
   `lastGood` stays `b`, `lastError` stays none, failureCount stays 0.
   A returns `toStateAt Bcache 200`.

Implications:
- The monotone ticket gate prevents A from clobbering B's `lastGood`, timestamp,
  or error state. Good.
- **Asymmetry at the return value:** A's late error is absorbed: A returns
  `FeedState` projected from B's committed cache at `commitNow = 200`. If `b`
  was successful at mono 100 with TTL < 100, B's state at 200 can already be
  stale, so the late *older* request returns a stale state with no failure/backoff
  recorded for A's error. A late older failure does not trigger retry backoff;
  backoff and 60 000 ms stale suppression are governed only by the newest
  committed ticket.
- **Tickets are per attempt, not per completion order.** If A (ticket 1) is a
  forced refresh issued first and B (ticket 2) is a fast TTL refresh issued after
  it, B always wins even if B returns an error while A returns `.ok a`. Ticket 2's
  error commits (`lastError = e`, failureCount 1) and A's later success is
  discarded. Callers must not assume "latest successful fetch wins".
- **`nextRequestId`/`committedRequestId` are new fields on `FeedCache`.** Verified
  below: this breaks `applyResult`'s `.ok` branch unless it is rewritten.

## Findings after checking `Weather/Cache.lean`

### F1 (critical, correctness): current `applyResult` `.ok` branch wipes new fields

`Weather/Cache.lean:92-104` constructs the success record with an explicit
literal:
```lean
| .ok value =>
    { lastGood := some value
      lastSuccessAt := some (timestampOf value)
      lastSuccessMonoMs := some nowMs
      lastError := none
      lastFailureMonoMs := none
      failureCount := 0 }
```
With `nextRequestId`/`committedRequestId` added as defaulted fields, this literal
resets them to `0` / `none`. The `.error` branch uses `{ cache with ... }` and
does preserve them, so only successes wipe bookkeeping. This directly violates
Draft step 2 and `applyResult_preserves_bookkeeping`, and it breaks the race
guarantee in `commitIfNewer`, because `commitIfNewer` does:
```lean
let updated := c.applyResult nowMs result timestampOf
{ updated with committedRequestId := some ticket }
```
After a successful commit, `nextRequestId` collapses to 0 (while
`committedRequestId` becomes `some ticket`). Concrete consequence: after B
commits success with ticket 2, the next no-fetch or fetch plan issues ticket 1
(`0 + 1`), which is `< 2` and can never commit; the following plan issues ticket
2, which is also rejected (`2 < 2` false); only ticket 3 is accepted. Two
freshly issued requests are lost / starve after every success. In an adversarial
schedule: A ticket1, B ticket2 -> B succeeds (nextRequestId reset 0,
committed=some 2); C plans ticket1, D plans ticket2; both fetches run and both
are rejected; the cache serves B's old value indefinitely across C/D refreshes.

Fix: change the `.ok` branch to `{ cache with lastGood := ..., ... }` (or
explicitly copy `nextRequestId`/`committedRequestId`), preserving all existing
six-field success semantics. Do NOT rely on default fields to preserve values
across record literals. Also add a test/theorem that after a `.ok` commit,
`nextRequestId` is unchanged from the planning snapshot (`ticket`).

### F2 (behavior preservation): `now` is sampled at a different time and twice

`resolveFeed` (`Weather/Cache.lean:114-125`) calls `now` exactly once at entry,
uses that `nowMs` for `needsRefresh`, for `applyResult`, and for `toStateAt`.
Draft step 4-5 instead calls `commitNow ← now` **after** `fetch` and uses
`commitNow` for both commit and returned state. Consequences even with a single
quiescent request:
- `lastSuccessMonoMs` / `lastFailureMonoMs` shift from fetch-start time to
  fetch-completion time (changes TTL expiry, stale age, and backoff start by the
  fetch duration).
- Returned `toStateAt` uses completion time instead of request time, changing
  stale 60 000 ms suppression and stale/fresh status near boundaries.
- `now` is invoked twice per refresh instead of once; with a stateful/ticking
  `now` action (as in `Test.lean`'s `nowRef.get` plus tests using `pure N` and
  mock counters), the extra call is observable and the `single_request_shared_matches_resolveFeed`
  theorem as stated only compares two helpers at the *same* `nowMs`, so it does
  not catch this.
- Failure fallback with backoff: after an error, Draft commits at completion
  timestamp, so the next request's backoff window starts later than `resolveFeed`
  would have set it, violating "preserve ... backoff ... inclusive deadlines".

Proposed change: either (a) capture `requestNow ← now` once before the atomic
plan and reuse that same timestamp for both `commitIfNewer` and `toStateAt`
(matching `resolveFeed` exactly), or (b) explicitly amend the contract to permit
completion-time semantics and update tests/theorems. Option (a is the only one
consistent with "Preserve resolveFeed ... behavior").

### F3 (`single_request_shared_matches_resolveFeed` missing well-formedness premise)

The theorem applies `commitIfNewer c (issueTicket c)` unconditionally. If `c` is
an arbitrary `FeedCache` with `committedRequestId = some k` and
`nextRequestId < k` (constructible because the fields are public defaults), then
`issueTicket c = nextRequestId + 1 ≤ k`, so `ticketIsNewer` is false and
`commitIfNewer` returns `c` unchanged, which is not `feedFields (c.applyResult ...)`.
The theorem is false absent an invariant such as
`∀ committed, committedRequestId = some committed → committed < nextRequestId + 1`
(or at least `ticketIsNewer` true). Add the premise or prove an invariant that
initial cache and every `planShared`/`commitIfNewer` transition preserve it.
Relatedly, `issueTicket_positive` is trivially true, but the real needed invariant
is strict growth of tickets across planning: `planShared` increments
`nextRequestId` under the same atomic ref update as the snapshot, and F1's fix
must keep it monotone across commits.

### F4 (atomicity implementation risk): plan/commit updates must be linearizable

Draft requires the decision + ticket issuance in one `IO.Ref` update, and the
commit check + apply in one update. In Lean's `IO.Ref`, plain `get` then
`set`/`modify` is a race. Ensure `modifyGet` is used as a single atomic
operation for both the plan step and the commit step, and verify whether the
toolchain's `IO.Ref.modifyGet` actually performs the read and write atomically
(or implement via a `Std.Mutex`/atomic primitive). Also ensure no `fetch` or
`now` call occurs inside the atomic section (Draft's step 4 respects this; step 3
must not evaluate `needsRefresh` outside the lock before reading `nextRequestId`).

### F5 (missing return/behavior detail): rejected commit still returns state, but concurrency changes failure counting

If ticket 1 fails and commits before ticket 2 fails (both overlapping):
- ticket 1 applies `.error` -> `failureCount = failureCount + 1`;
- ticket 2 then applies `.error` to the updated cache -> `failureCount + 2`
  from a single overlapping refresh burst.
If ticket 2 finishes first, ticket 1 is rejected and `failureCount` increments
only once. Thus backoff escalation depends on completion order of overlapping
attempts, even though each attempt is "newer" at issuance. This does not violate
"newer wins" but is a behavioral change from sequential `resolveFeed` and should
be documented/tested. If preservation of one failure increment per wave is
required, only the newest ticket should be allowed to commit *any* outcome; the
current numeric gate already does that for completion after newer commit, but
cannot undo an older commit that happened before a newer fetch finished. Consider
whether an in-flight newer ticket should suppress committing an older ticket
entirely (e.g. require `ticket = nextRequestId` or track highest in-flight), or
accept and document the order dependence. At minimum state the intended semantics.

### F6 (minor): `deriving Repr` output and exhaustive construction

`FeedCache` derives `Repr`; adding fields changes `repr` output (could affect
logged output/golden tests, though `Test.lean` only uses `{}` construction and
field access). `Test.lean:31` uses `let empty : FeedCache String := {}`, which
remains fine with defaults. No positional constructor use was found in the
checked files. Check any other modules not inspected before adding fields.

### F7 (minor): `feedFields` / `toStateAt` stale suppression interplay

Draft `feedFields` copies only the six old fields and omits bookkeeping, which is
fine for projection, but `commitIfNewer_newer_applies` and
`single_request_shared_matches_resolveFeed` only prove `feedFields` equality;
they do not prove `toStateAt` equality. Add a theorem that for equal old fields
`toStateAt` agrees (trivially by definition) and include the no-fetch path
equivalence (`planShared` serve branch returns `toStateAt snapshot requestNow`,
matching `resolveFeed`'s `cache` entry; currently no theorem states serve-path
equivalence to `resolveFeed` when fresh).

## Proposed concrete revisions to Draft

1. In `applyResult` specification, require `.ok` branch to use `{ cache with ... }`
   or explicitly copy `nextRequestId`/`committedRequestId`; state that a literal
   without them is non-conforming (F1).
2. Replace Draft step 4-5 `commitNow ← now` with either reuse of `requestNow`
   captured once before planning, or explicitly document/test the timing change
   (F2). If preserved behavior is mandatory, use the single `requestNow`.
3. Add well-formedness invariant/premise for `single_request_shared_matches_resolveFeed`
   and for ticket monotonicity (F3): e.g.
   `WellFormed c := match c.committedRequestId with | none => True | some k => k ≤ c.nextRequestId`.
   Prove plan/commit/applyResult preserve it.
4. Specify single atomic `modifyGet` for both plan and commit, and no IO inside
   atomic sections (F4). Spell out the commit gate runs against the *current* ref
   value at completion time, not the planning snapshot.
5. Document/test overlapping-failure counting and whether an in-flight newer
   ticket blocks older commits, or accept order-dependent failure counts (F5).
6. Add serve-path theorem and `toStateAt` projection theorem (F7).
