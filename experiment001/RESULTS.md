# Frozen experiment archive

Archived as-is from the pilot defined in [protocol.md](protocol.md). No trial source, tests, snapshots, or logs were changed or fixed; only `results/` and this report were written.

## Totals by arm (R1–R5 Pi runs)

Setup judge report excluded. Sums use the supplied run-output figures; per-release rows are in [results/trials.csv](results/trials.csv).

| Arm | Pi seconds | Total tokens (incl. cached) | USD | Independent checks (R1–R5) | R5 Race |
|---|---:|---:|---:|---:|---:|
| A | 225.3 | 1,247,784 | 0.071355 | 133/133 | 6/6 |
| B | 257.1 | 1,650,398 | 0.090114 | 133/133 | 6/6 |
| C | 375.7 | 2,859,782 | 0.139002 | 133/133 | 3/6 |
| **All arms** | **858.1** | **5,757,964** | **0.300471** | — | — |

## Per-release metrics

| Arm | R1 s / tok / USD | R2 s / tok / USD | R3 s / tok / USD | R4 s / tok / USD | R5 s / tok / USD |
|---|---|---|---|---|---|
| A | 38.6 / 192,486 / 0.012666 | 23.4 / 141,274 / 0.007176 | 57.3 / 386,157 / 0.020813 | 42.1 / 230,602 / 0.015003 | 63.9 / 297,265 / 0.015697 |
| B | 49.7 / 227,210 / 0.015813 | 26.7 / 152,247 / 0.008655 | 49.4 / 275,701 / 0.018751 | 34.9 / 176,716 / 0.013482 | 96.4 / 818,524 / 0.033413 |
| C | 47.9 / 253,870 / 0.016014 | 30.7 / 188,849 / 0.011496 | 115.3 / 642,536 / 0.043403 | 75.3 / 675,809 / 0.027806 | 106.5 / 1,098,718 / 0.040283 |

## Independent checks

| Release | Checks |
|---|---|
| R1 | 11/11 all arms |
| R2 | 17/17 all arms |
| R3 | 31/31 all arms |
| R4 | 37/37 all arms |
| R5 | 37/37 regression all arms; Race: A 6/6, B 6/6, C 3/6 |

Reruns from the archived A/B/C roots (`lake env lean --run ../judge/...`, first run saved, all under 60 s; see [results/rerun_checks.csv](results/rerun_checks.csv) and [results/rerun_timings.txt](results/rerun_timings.txt)):

| Arm | `Judge.lean 4` | `Race.lean` | Logs |
|---|---|---|---|
| A | 37/37 (1.35 s) | 6/6 (0.90 s) | [judge](results/judge_r4_A.log), [race](results/race_r5_A.log) |
| B | 37/37 (1.42 s) | 6/6 (0.89 s) | [judge](results/judge_r4_B.log), [race](results/race_r5_B.log) |
| C | 37/37 (1.30 s) | 3/6 (0.88 s) | [judge](results/judge_r4_C.log), [race](results/race_r5_C.log) |

C's Race failures are the equal-millisecond case: `commitIfNewer` accepts `nowMs = prev` (last commit at the same timestamp wins), so the late older success/failure overwrites the newer result. Strict timestamp-order theorem `commitIfNewer_rejects_older_strict` only covers `nowMs < prev`, which is insufficient to order requests/completions when timestamps tie.

## Findings and limitations

- **R1 anticipation:** A and B implemented retry-after-failure (R2 behavior) already at R1; C implemented R1 literally without retry. See [A/r1](A/r1/decisions.md), [B/r1](B/r1/analyze.md), [C/r1](C/r1/decisions.md).
- **C proof caveat (guard):** C's guard proofs (`resolveFeed_guard_force_bypasses_backoff`, `resolveFeed_guard_backoff_blocks`) repeat the pure guard/`needsRefresh` condition; they do not prove IO fetch-call behavior, which remains dynamically tested. See [C/r5 limitations](C/r5/limitations.md).
- **C proof caveat (ordering):** strict timestamp order does not imply request/completion order under equal timestamps; Race 3/6 reflects this. See [C/r5 theorems](C/r5/theorems.md) and [C/r5 limitations](C/r5/limitations.md).
- **Scope:** one trajectory per arm per release; no statistical generalization. Each release was a single Pi session with role phases (analysis/development/QA/review) in that same session, and arms were isolated by instructions rather than an enforced separate-agent boundary; no feedback from independent checks reached the trials.
- **Archive state:** final snapshots are [A/Weather/Cache.lean](A/Weather/Cache.lean), [B/Weather/Cache.lean](B/Weather/Cache.lean), [C/Weather/Cache.lean](C/Weather/Cache.lean), with checks in [A/r5](A/r5/checks.md), [B/r5](B/r5/checks.log), [C/r5](C/r5/checks.md) and all release artifacts under `A/r1..r5`, `B/r1..r5`, `C/r1..r5`.

## Repro commands

Judge reruns (from repository root, saving the first run to `results/`):

```bash
for d in A B C; do
  (cd "$d" && lake env lean --run ../judge/Judge.lean 4) > "results/judge_r4_${d}.log" 2>&1
  (cd "$d" && lake env lean --run ../judge/Race.lean) > "results/race_r5_${d}.log" 2>&1
done
```

Original judge sources: [judge/Judge.lean](judge/Judge.lean), [judge/Race.lean](judge/Race.lean).
