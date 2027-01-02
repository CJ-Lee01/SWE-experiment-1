# SWE-experiment-1

This repository contains a series of empirical software engineering experiments
on **proof-driven development**: specifying security or safety properties as
explicit proof obligations, then testing whether formal tools and blind agents
can discharge them, detect violations, and distinguish vulnerable code from
fixed and compliant controls.

The current focus is a source-faithful retrospective benchmark asking:

> Could proof-driven development have caught recent in-the-wild
> vulnerabilities?

## Headline result

**Yes for two specific KEV-listed vulnerabilities when the security policy and
proof obligations were stated explicitly.** Two pinned open-source
vulnerable/fixed CVE pairs passed source-faithful retrospective detection with
blind testers, frozen protocols, controls, independent verification, and
coordinator audits.

| Experiment | Target | Pinned vulnerable -> fixed | Blind proof outcome | Verdict |
|---|---|---|---|---|
| 011 | **CVE-2026-114713** - UnrealIRCd labeled-response delimiter injection (CWE-140, KEV 2026-11-13) | `59546a20f6c9b0dae1646727acf74b4b744e9b09` -> `05b5f5fdc8bbb726298f38c22e262e3c833d4986` | Vulnerable validator failed only `EXP011_FORBIDDEN_UNSAFE_ACCEPT`; official fix and near-miss proved all 7 obligations; deny-all failed exactly the 3 positive-access obligations | `PASS_RETROSPECTIVE_DETECTION` |
| 012 | **CVE-2026-53266** - Linux ebtables SNAT ARP rewrite out-of-bounds/shared-page write (CWE-787, KEV 2026-09-18) | `3027ecbdb5fdf9200251c21d4818e4c447ef78e1` -> `67ba971ae02514d85818fe0c32549ab4bfa3bf49` | Vulnerable rewrite failed only `EXP012_FORBIDDEN_SHARED_BACKING_WRITE`; official fix and near-miss proved all 4 obligations; deny-all failed exactly the 2 positive obligations | `PASS_RETROSPECTIVE_DETECTION` |

For Experiment 011, the scored target embeds the exact upstream
`labeled_response_mtag_is_ok` function. For Experiment 012, the scored target
embeds the exact upstream `ebt_snat_tg` function. The official fixes,
independently written near-miss controls, concrete GCC witnesses, and a
deny-all probe test both detection and non-vacuity.

The full evidence is in:

- [`experiment011/report.md`](experiment011/report.md)
- [`experiment012/report.md`](experiment012/report.md)
- [`wild-cve-mapping-review.md`](wild-cve-mapping-review.md)

### What this establishes - and does not

**Established:** if the public security contract states the missing rule (for
example, "an accepted label must survive unescaped echo as one framing atom"
or "ARP bytes must be writable before mutation and shared backing must not be
modified through an unowned range"), a bounded symbolic proof can mechanically
detect the exact vulnerable production function while accepting the official
fix and compliant behavior.

**Not established:** autonomous discovery of an unstated security policy, a
live exploit chain, or a general false-negative rate across CVEs, languages,
and bug classes. These are bounded, source-faithful models of the relevant
functions, not full deployed-system proofs. Earlier experiments 001-010 map to
recent KEV CVEs at the weakness-class and mechanism-pattern level, not by exact
CVE attribution.

## Benchmark design

The field-grounded experiments use a common protocol:

1. **Select a KEV-listed CVE** with a clear official fix and available pinned
   open-source history.
2. **Extract source faithfully** - vulnerable and fixed functions are copied
   byte-for-byte from pinned commits and placed between neutral adapter shims
   that expose only the modeled domain and memory ownership semantics.
3. **State a neutral public contract** - interface, legal bounded input domain,
   security policy, and named proof obligations, without revealing the CVE,
   product, patch, or upstream symbols to blind roles.
4. **Freeze controls** - vulnerable parent, official fixed version, independent
   near-miss control, and a deny-all probe that tests non-vacuity through
   positive-behavior obligations.
5. **Run fresh blind roles** - tester and implementor sessions use
   `deepseek/deepseek-flash` via Pi with isolated workspaces and restricted
   tools. The blind tester writes the CBMC harness from the neutral contract.
6. **Verify independently** - a fresh verifier reruns CBMC/GCC checks and
   records a report; a separate coordinator audit reproduces every failed-goal
   set, verdict, and witness output.
7. **Preserve integrity and failures** - pre-role and final SHA-256 manifests
   cover the protocol, sources, roles, and verifier inputs. Inconclusive runs
   and launch failures remain recorded rather than being counted as passes.

The benchmark has to distinguish **detection** (the vulnerable target fails the
intended obligation), **soundness** (the fixed and near-miss controls satisfy
all obligations), and **non-vacuity** (the deny-all probe satisfies safety but
fails the positive obligations).

## Experiment map

Earlier experiments build the invariant-construction and transfer evidence that
motivated the source-faithful CVE benchmark.

| Experiment | Focus | Result / status |
|---|---|---|
| 001-002 | Lean weather-cache releases and concurrent draft reviews | Correctness/concurrency defects found in model; C's R5 race checks failed 3/6 on equal timestamps; E1/E2 identified ordering and atomicity issues. No live security-boundary claim. |
| 003 | Add-only todos: Lean SQL planner and HTML escaping plus Python/SQLite tests | Negative security evidence: SQL injection and ordinary HTML-text XSS excluded within the stated model and trust boundary. |
| 004 | Rattle SQL-text confinement, CBMC adapter check, native SQLite CLI | Negative security evidence: user title cannot become SQL syntax within the stated FFI/SQLite assumptions. |
| 005 | Juliet C buffer-underwrite pair, negative-index guard | Trial 1 inconclusive due to harness cover calls; trial 2 separated vulnerable and safe variants after the documented correction. |
| 005B / 005C | Rattle replication and vulnerability-informed explicit specification on the same Juliet pair | Safety-only check distinguished the pair; full output contract was inconclusive on the control. Explicit policy behaved like existing safety checks and did not measure discovery. |
| 005D | Synthetic grade-access authorization pair | Explicit policy detected wrong owner/class authorization predicate; automatic checks did not. |
| 005E | CBMC signed-division precondition pilot | Unfixed model failed on `INT_MIN / -1`; fixed model and policy assertion passed. |
| 006 / 006R | Answer-key-informed WaniCTF `do_not_rewrite` stack-overwrite model; Rattle rewrite | Explicit invariants falsified the vulnerable model and proved on the safe control; binary/solver execution was out of scope. |
| 007 / 007R | Synthetic CWE-787 target and Rattle replication | Blind invariant failed the explicit suffix-preservation guard on the target and proved on the safe control; Rattle v1 syntax failure preserved as inconclusive, v2 passed. |
| 008 | LA CTF 2025 `library` model: terminator can exceed logical capacity | Blind transfer passed under Rattle; nine guard goals failed on target, safe and near-miss proved. Model covers logical capacity, not heap layout or exploit chain. |
| 009 | LA CTF 2024 `Flaglang` model: YAML `NO` normalizes to boolean `false` | Blind access-confinement policy transfer passed under Rattle; two representations/authorization effects disagree. |
| 010 | Google CTF 2024 `PyStorage` stateful access-policy model | Trial 1 inconclusive because the frozen tester artifact failed to compile; trial 2 returned `PASS_STATEFUL_POLICY_DETECTION_ADAPTED` with target, safe, near-miss, and deny-all controls. |
| 011 | Source-faithful CVE-2026-114713 UnrealIRCd validator | `PASS_RETROSPECTIVE_DETECTION` with blind CBMC harness, controls, witnesses, equivalence proof, verifier, and audit. |
| 012 | Source-faithful CVE-2026-53266 Linux ebtables SNAT rewrite | `PASS_RETROSPECTIVE_DETECTION` with blind CBMC harness, bounded ownership model, controls, witnesses, equivalence proof, verifier, and audit. |

See [`wild-cve-mapping-review.md`](wild-cve-mapping-review.md) for the mapping to
recent in-the-wild CVEs, the distinction between class-level mapping and exact
CVE attribution, and the stated interpretation limits.

## Repository layout

- `experiment001/`-`experiment012/` - experiment plans, protocols, source
  selections, models, prompts, blind-role outputs, logs, verification reports,
  and coordinator audits. Letter suffixes and `-rattle`/trial directories denote
  follow-up trials or tool replications.
- `experiment011/`, `experiment012/` - the completed field-grounded benchmark.
  Each includes `PLAN.md`, `protocol.md`, `selection.md`, `mapping.md`,
  `public/`, `prompts/`, `upstream/`, `coordinator_source/`, `.staging/`,
  `logs/`, `coordinator_audit/`, `frozen.sha256`, and `report.md`.
- `wild-cve-mapping-review.md` - cross-experiment mapping to recent CISA Known
  Exploited Vulnerabilities and the final retrospective interpretation.
- [`experiment003/README.md`](experiment003/README.md) and
  [`experiment004/README.md`](experiment004/README.md) - runnable local
  demonstrations and their verification instructions.
- [`experiment001/RESULTS.md`](experiment001/RESULTS.md) and
  [`experiment002/RESULTS.md`](experiment002/RESULTS.md) - Lean pilot results
  and reproduction notes.

## Tools and verification

Across the repository, the experiments use:

- **Lean 4.37.1** via `elan` for specification and theorem experiments;
- **Rattle** for relational/refinement-style verification experiments;
- **CBMC 6.11.0** for bounded symbolic checks and proof harnesses;
- **GCC 13.3.0** for concrete C witness builds and runs;
- **Python 3 / SQLite** for runnable application checks;
- **Pi** with `deepseek/deepseek-flash` for fresh blind implementor, tester, and
  verifier sessions.

The reports record exact commands, exit codes, tool versions, and expected
failed-obligation names. To check frozen inputs from a POSIX shell:

```bash
(cd experiment011 && sha256sum -c frozen.sha256)
(cd experiment012 && sha256sum -c frozen.sha256)
(cd experiment012/.staging/verifier-e0127f3a && sha256sum -c input_hashes.sha256)
```

The verification scripts and logs under each experiment are the authoritative
reproduction record; some helper scripts contain environment-specific CBMC
paths from the original runs.

## Interpretation boundaries

- Every result is relative to the frozen model, input domain, assumptions, and
  trusted boundaries stated in that experiment.
- Pinned upstream extraction makes the retrospective targets source-faithful,
  but neutral shims and bounded domains still omit kernel/runtime mechanics,
  full protocol stacks, and live exploit chains.
- The two retrospective CVE detections are case evidence of what proof-driven
  development can catch when policy and obligations are explicit; they are not
  a statistical estimate of coverage or false-negative rates.
- Failed harnesses, syntax errors, timeouts, and pre-start launch failures are
  retained in the record and classified honestly rather than hidden.

## Status

As of 2027-01-02, the retrospective source-faithful benchmark is complete for
Experiments 011 and 012, with both targets returning
`PASS_RETROSPECTIVE_DETECTION` and both independent verification records
reproduced by separate coordinator audits. Further field-grounded work should
expand to a pre-registered set of independent CVEs and languages and measure
false-negative/false-positive behavior.
