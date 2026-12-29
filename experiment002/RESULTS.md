# Experiment 002 — R5 `Weather.resolveShared` replication (archive)

Descriptive pilot, two fresh sessions per arm, all calls `deepseek/deepseek-flash`. Protocol: [protocol.md](protocol.md); supplemental setup: [followup.md](followup.md). Per-call metadata: [trials.csv](trials.csv). Judge sources: [judge/Judge.lean](judge/Judge.lean), [judge/Race.lean](judge/Race.lean).

## Outcome summary

- **A/B/C:** 2/2 complete each (6/6 trials). Each passed build, local tests, `Judge.lean 4` 37/37, and `Race.lean` 6/6 (two same-clock schedules).
- **D:** drafts and implementations succeeded and both implementations passed the same checks, but both original independent reviewers were killed at the 60 s timeout with **no `Review.md`**; cause is unconfirmed. Thus **0/2 complete reviews** (D1 and D2 remain incomplete under the full protocol). Original D results/files were not changed.
- **E (supplemental):** E1/E2 were rebuilt from the common baseline with `Draft.md` copied from D1/D2 respectively (SHA-256 equal; no D reviews, notes, or implementations copied). Both supplemental reviews completed and saved `Review.md`; both implementations passed the same checks. This is a feasibility rerun, not a replacement for D.
- **Independent check (this archive):** all 10 archived Lean directories built with `lake build Weather.Cache`, local `Test.lean` runs exited 0 with `ALL TESTS PASSED`, `Judge.lean 4` reported 37/37 on all 10, and `Race.lean` reported 6/6 on all 10. No `sorry`, `axiom`, or `unsafe` found in `Weather/Cache.lean` or `Test.lean` across A1..E2; `Weather/Domain.lean`, `lakefile.toml`, and `lean-toolchain` match `experiment001/base` by SHA-256.

### Independent check table

| Trial | Build | Local tests (PASS) | Judge 4 | Race 5 | Evidence |
|---|---|---|---|---|---|
| A1 | pass | 164/164 | 37/37 | 6/6 | [Notes](A1/Notes.md), [Cache](A1/Weather/Cache.lean), [Test](A1/Test.lean) |
| A2 | pass | 158/158 | 37/37 | 6/6 | [Notes](A2/Notes.md), [Cache](A2/Weather/Cache.lean), [Test](A2/Test.lean) |
| B1 | pass | 151/151 | 37/37 | 6/6 | [Notes](B1/Notes.md), [Contract](B1/Contract.md), [Cache](B1/Weather/Cache.lean), [Test](B1/Test.lean) |
| B2 | pass | 155/155 | 37/37 | 6/6 | [Notes](B2/Notes.md), [Contract](B2/Contract.md), [Cache](B2/Weather/Cache.lean), [Test](B2/Test.lean) |
| C1 | pass | 144/144 | 37/37 | 6/6 | [Notes](C1/Notes.md), [Draft](C1/Draft.md), [Cache](C1/Weather/Cache.lean), [Test](C1/Test.lean) |
| C2 | pass | 153/153 | 37/37 | 6/6 | [Notes](C2/Notes.md), [Draft](C2/Draft.md), [Cache](C2/Weather/Cache.lean), [Test](C2/Test.lean) |
| D1 | pass | 147/147 | 37/37 | 6/6 | [Draft](D1/Draft.md), [Notes](D1/Notes.md), [Cache](D1/Weather/Cache.lean), [Test](D1/Test.lean); `Review.md` absent |
| D2 | pass | 153/153 | 37/37 | 6/6 | [Draft](D2/Draft.md), [Notes](D2/Notes.md), [Cache](D2/Weather/Cache.lean), [Test](D2/Test.lean); `Review.md` absent |
| E1 | pass | 151/151 | 37/37 | 6/6 | [Draft](E1/Draft.md), [Review](E1/Review.md), [Notes](E1/Notes.md), [Cache](E1/Weather/Cache.lean), [Test](E1/Test.lean) |
| E2 | pass | 145/145 | 37/37 | 6/6 | [Draft](E2/Draft.md), [Review](E2/Review.md), [Notes](E2/Notes.md), [Cache](E2/Weather/Cache.lean), [Test](E2/Test.lean) |

## D failures and artifacts

| Trial | Draft | Review | Implementation | Recorded failure evidence |
|---|---|---|---|---|
| D1 | [Draft.md](D1/Draft.md), 25.3 s | killed at 60 s, 33,366 tokens, $0.002316 | 106.4 s, passes checks | No `D1/Review.md`; [D1/Notes.md](D1/Notes.md) records `Review.md` absent and proceeding from draft only |
| D2 | [Draft.md](D2/Draft.md), 31.4 s | killed at 60 s, 30,412 tokens, $0.001750 | 104.5 s, passes checks | No `D2/Review.md`; [D2/Notes.md](D2/Notes.md) records `Review.md` absent and proceeding from draft only |

Both reviewer calls consumed exactly 60 s before termination and produced no written review artifact. There is no confirmed cause beyond the timeout/missing artifact; no retry of the original D trials was performed. D draft and implementation artifacts remain in [D1](D1) and [D2](D2). E1/E2 reviews and early-save instructions are at [E1/Review.md](E1/Review.md) and [E2/Review.md](E2/Review.md); E drafts match D1/D2 drafts byte-for-byte.

## Proof/source review notes

- **C1:** exactly nine helper proofs, covering backoff bounds, `applyResult` fields/state freshness/suppression, and `staleSuppressed`/`toStateAt`; they skip commit/ticket ordering. The runtime `resolveShared` still contains the ticket check, but it is not covered by C1's Lean proof evidence. See [C1/Weather/Cache.lean](C1/Weather/Cache.lean).
- **C2:** proves ticket rejection (`acceptsCommit_rejects_old`, `commitIfNewer_rejects_old`) plus acceptance/monotonicity and refresh/state helpers. See [C2/Weather/Cache.lean](C2/Weather/Cache.lean).
- **E1:** proofs preserve counters/tickets (`applyResult_preserves_tickets`, `rejected_commit_preserves_feed_fields` including `failureCount`, `nextTicket`, `committedTicket`, plus monotonic/unique reservation lemmas). See [E1/Weather/Cache.lean](E1/Weather/Cache.lean).

## Recorded cost/time sums (call metadata only)

Per-call rows are in [trials.csv](trials.csv). Means are per trial (replicate); D includes its killed 60 s reviewer calls. E-marginal excludes the shared draft costs; E-with-D-draft attributes each copied D draft to E for comparison and is not an additional billed run.

| Arm | Calls | Total time (s) | Mean time/trial (s) | Tokens incl. cache | USD | Notes |
|---|---:|---:|---:|---:|---:|---|
| A | 2 | 213.9 | 106.95 | 2,149,932 | 0.082849 | 2/2 complete |
| B | 2 | 216.5 | 108.25 | 1,918,522 | 0.073687 | 2/2 complete |
| C | 2 | 257.4 | 128.70 | 2,608,058 | 0.093704 | 2/2 complete |
| D | 6 | 387.6 | 193.80 | 2,063,382 | 0.101331 | 0/2 complete reviews; 120 s is 2 killed reviews |
| E marginal | 4 | 257.8 | 128.90 | 1,509,535 | 0.100107 | reviewer + implementer only |
| E with D draft | 6 | 314.5 | 157.25 | 1,649,171 | 0.121322 | E marginal + D1/D2 draft calls |

All 16 recorded calls total 1,333.2 s, 10,249,429 tokens incl. cache, and $0.451678 (actual metadata rows; E-with-draft is an attribution view, not extra spend).

## Repro commands

Run from the experiment root (`experiment002`):

```bash
for d in A1 A2 B1 B2 C1 C2 D1 D2 E1 E2; do
  (cd "$d" && lake build Weather.Cache)
  (cd "$d" && lake env lean --run Test.lean)
  (cd "$d" && lake env lean --run ../judge/Judge.lean 4)
  (cd "$d" && lake env lean --run ../judge/Race.lean)
done
rg -n "sorry|axiom|unsafe" A1 A2 B1 B2 C1 C2 D1 D2 E1 E2 -g '*.lean'
```

Expected check strings: `ALL TESTS PASSED`; `SUMMARY release=4 pass=37 fail=0`; `SUMMARY release=5 pass=6 fail=0`. `Race.lean` checks the two same-clock schedules (older-success and older-failure overlap), six assertions total.

## Limitations

- One trajectory per trial, two trials per arm: descriptive pilot only, no statistical inference or ranking claim.
- Original D reviewer failure cause is unconfirmed; observed evidence is 60 s termination, missing `Review.md`, and the D notes. E differs from D by supplemental timeouts/early-save instructions and reused drafts, so D vs E is confounded by session/setup changes.
- E is supplemental feasibility only and does not overwrite or replace D1/D2 results or artifacts.
- Independent checks validate the archived final files on this machine; concurrency is exercised by the race tests/IO atomic operations, not a formal IO history proof. Proof coverage varies by arm as noted above.
