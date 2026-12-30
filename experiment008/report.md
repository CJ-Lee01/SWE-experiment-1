# Experiment 008 — Blind invariant transfer to a second CTF

**Date:** 2026-12-30

**Verdict:** `PASS_BLIND_TRANSFER_RATTLE`

**Reuse level:** **R1 — schema reuse** (common proof tactic is R0 — literal
reuse)

**Tooling:** Rattle `3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel 9.3.1,
WSL2 Linux x86_64

## 1. Executive summary

The blind tester received only the frozen public interface for a neutral
bounded-copy macro (`record_impl::exp008_copy!`), the declared vulnerability
class (caller-destination CWE-787), the common proof tactic, and the Round 1
guard-invariance schema. From those inputs it wrote 17 assertions:
`EXP008_GUARD_0` through `EXP008_GUARD_15` (`i < dst_words || storage[i] ==
before[i]`) and `EXP008_RETURN_LE_DST` (`ret <= dst_words`).

Run against the hidden target, the Rattle proof fails exactly nine explicit
goals — `EXP008_GUARD_0` through `EXP008_GUARD_8` — with no
implementation-side bounds, cast, arithmetic, loop, or panic obligation
failure. The identical invariant and tactic prove on both the safe control and
the in-bounds near-miss control. Concrete legal witnesses demonstrate the
target's guard write and reciprocal control behavior without panic. An
independent verifier and a separate coordinator audit in a distinct Bazel
package produced identical exit codes and failed-goal lists.

This satisfies all five hypotheses: detection, soundness, transfer,
non-vacuity, and blindness.

## 2. Challenge selection and source-to-model fidelity

### Selected challenge

**LA CTF 2025 — `library`**, from `uclaacm/lactf-archive` at pinned commit
`3379d4a7b36680764a34e7dc817cc3c94c244764` (MIT license).

- Vulnerable source: `2025/pwn/library/library.c`, SHA-256
  `13ff9b0188f17698232a2c6b4261f9379b7f9e235ea1d0447a842688b9880156`.
  - Lines 97–105 validate `0 <= len <= 0x10000`, allocate
    `book->review = malloc(len)`, and execute
    `book->review[read(0, book->review, len)] = 0;`.
- Organizer solver: `2025/pwn/library/solve.py`, SHA-256
  `f7c49e753f8646325aae72e0043789174e9f689cb87984aad6ccb1a32e2e5249`.
  - `add(b0, 0x38, b"A"*0x30 + p64(0x1a0))` sends exactly `0x38` bytes for a
    `0x38`-capacity review, placing the terminating NUL at index `0x38`, one
    past declared capacity.

The source and solver were read as data only in coordinator space. No supplied
challenge binary or organizer solver was executed.

### Why it qualified

- Public pinned source, problem statement, license, and organizer solver.
- Clear capacity rule and an independently justified minimal safe control.
- The defect is a single loop-free boundary operation after a bounded copy,
  faithfully representable without handwritten loop invariants.
- Physical storage and logical capacity are explicit and separate; the
  out-of-capacity write remains inside the modeled physical array, so it is
  observed by the guard invariant rather than a built-in bounds obligation.
- The mechanism differs materially from Experiment 007R: the store index is
  the bounded-copy return count, the terminator is normally in-bounds for
  short inputs, and the guard write occurs only when the copy saturates the
  declared capacity.

Other candidates (Google CTF `knife` and `Compression`, SunshineCTF
`ChessFEN`, and others) were excluded because they required pointer/layout
abstractions, large parser/decompression loops, or were not clean
declared-capacity destination helpers. Full rationale and file hashes are in
`selection.md` and `logs/shortlist_research.md`.

### Frozen model

The source-to-model mapping in `mapping.md` is:

| Source | Rattle model |
|---|---|
| Declared review length `len` | `dst_words: usize`, legal `dst_words <= 8` |
| Bounded read stream/count | `input: [u32; 16]`, `input_len: usize`, `input_len <= 16`; `count = min(input_len, dst_words)` |
| Allocated `book->review[0..len)` | Caller-owned `storage: [u32; 16]`, logical destination `[0, dst_words)` |
| `review[len]` observation | Guard words `storage[dst_words..15]` |
| Unconditional NUL terminator store | Unconditional `storage[count] = 0u32` |

The macro copies `count` words with eight guarded constant-index stores and
then unconditionally executes `storage[count] = 0u32`. Under the legal
preconditions `count <= dst_words <= 8 < 16`, so the target's violating write
stays inside physical storage and triggers no built-in array-bounds failure.
When `input_len < dst_words`, the same store writes a legitimate in-destination
terminator.

### Controls

- **Safe control** (`safe_control/impl.rt`, SHA-256 `7b12a532...`): identical
  interface and copy behavior, with the terminator store guarded by
  `if count < dst_words`. This is the minimal semantic fix preserving every
  legitimate behavior; the organizer did not publish a separate fixed C file.
- **Near-miss control** (`safe_control/near_miss.rt`, SHA-256 `00ae59d6...`):
  the safe control plus `if dst_words > 0 { dst_ref[0] = 301989884u32; }`.
  This mutates an in-destination word while never touching guards, testing
  that the schema is not over-strong against in-bounds data changes.

## 3. Frozen invariant and reuse measurement

The tester received only `exp008_interface.md`, `reuse_schema.md`,
`proofs_Lib.antt`, and the tester prompt. Its output (`check.rt`, SHA-256
`deb58536...`) contains 17 isolated `#[total]` functions, each with one
explicit assertion and its own symbolic state:

- `EXP008_GUARD_0` .. `EXP008_GUARD_15`: `i < dst_words || storage[i] == before[i]`
- `EXP008_RETURN_LE_DST`: `ret <= dst_words`

Every function assumes only `input_len ≤ 16 × dst_words ≤ 8`, call-sites only
`record_impl::exp008_copy!`, and contains no loops, helper functions, `pub from`
import lines, or exploit-specific constants. Body operators are ASCII; Unicode
`≤`/`×` appear only in `requires`.

**Reuse classification (from `reuse_notes.md`):**

- Guard preservation (`EXP008_GUARD_0`..`15`): **R1** — same predicate family
  `i < d || a_after[i] == a0[i]`, instantiated with `N = 16`, `d <= 8`, new
  prefix and function names, explicitly unrolled because Rattle has no loop
  proofs here. No new condition or structural helper.
- Return upper bound (`EXP008_RETURN_LE_DST`): **R1** — same predicate family
  `r <= d`.
- Legal precondition: **R1** — public bounds only; no assumption such as
  `input_len <= dst_words`.
- Common proof tactic (`proofs_Lib.antt`): **R0** — reused literally,
  unchanged.
- **No R2 or R3 parts.**

Overall reuse level: **R1 (schema reuse)**.

### Retrospective cross-program check

The plan permits a retrospective same-library check only where the Experiment
007R and Experiment 008 interfaces can be normalized without changing
semantics. Experiment 007R is a CBMC C target (`exp007_decode`, byte input,
pointer destination with prefix guards), whereas Experiment 008 is a
loop-free Rattle target (`exp008_copy!`, fixed `[u32; 16]` arrays). Porting
007R into the Rattle interface would change both verification tool and
pointer/layout semantics, and porting 008 into CBMC would switch tools; the
007R artifacts are also frozen and must not be modified. The retrospective
library instantiation was therefore not performed. Transfer evidence for
Experiment 008 is the blind Rattle trial against the frozen Round 1 schema
above.

## 4. Role execution, isolation, and blindness record

Both active blind roles ran in fresh Pi sessions with the exact model
`deepseek/deepseek-flash` and only `read,write,edit` tools:

- **Implementor** — `.staging/impl-e008d4a7`: wrote `impl.rt` and
  `implementation_notes.md`. Coordinator preflight typechecked the macro and
  verified exact guard failures 0–8 plus a successful target witness. No
  correction round was needed. It received only the frozen public interface
  and the sanitized `implementation_brief.md`.
- **Tester trial v2** — `.staging/tester-e008d4a8`: wrote `check.rt` and
  `reuse_notes.md` from the interface, schema, and tactic only. It did not
  receive the target implementation, original source, challenge name, solver,
  safe control, or verifier harness.
- **Independent verifier** — `.staging/verifier-e008d4a8` (published copy under
  `verifier/`): fresh Pi session with shell access plus the verification
  packet; ran all builds/witnesses and wrote `verification_report.md` and logs.

No challenge recognition or identity leak was reported by any role. The
implementor and tester staging directories contain only neutral identifiers
(`record_impl`, `exp008_copy!`, `EXP008_*`). Challenge identity and pinned
source exist only under coordinator space (`selection.md`, `mapping.md`,
`coordinator_source/`). Latent familiarity with a public CTF in model weights
cannot be fully excluded by directory isolation; the tester's output contains
no challenge-specific names or values and is valid purely from the public
interface and schema.

### Failed Pi run: tester trial v1

The first blind tester run (fresh Pi session, `deepseek/deepseek-flash`,
`nonce e008d4a7`, `.staging/tester-e008d4a7`) produced the intended 16-guard
plus return-bound invariant and R1 notes, but also emitted a speculative item:

```rattle
pub from record_impl use exp008_copy
```

Rattle rejected it during typecheck with `error: expected an item` at line 3
before any proof goals were generated. That trial is classified
`INCONCLUSIVE`, the verifier was not launched on it, and all outputs are
preserved unchanged under `trials/v1_syntax_inconclusive/` (with coordinator
precheck log `logs/tester_typecheck_precheck.log`).

Trial v2 (`nonce e008d4a8`, fresh Pi session) reran the unchanged security
question and unchanged target implementation after the public interface and
tester prompt clarified only that the Bazel `deps` wiring supplies
`record_impl` and that `check.rt` must not include a `pub from` item. The
clarification added no vulnerability hint and changed no invariant predicate,
precondition, or proof rule.

## 5. Verification and coordinator audit

### Independent verifier results

Full report at `verifier/verification_report.md` (copy of
`.staging/verifier-e008d4a8/verification_report.md`), logs under
`verifier/logs/`.

| Step | Exit code | Result |
|---|---:|---|
| Target code/typecheck (`record_impl`, `check`) | 0 | pass |
| Target proof (`//exp008:check`) | 1 | exactly 9 explicit `EXP008_*` goals failed |
| Safe-control code/typecheck | 0 | pass |
| Safe-control proof | 0 | all 17 assertions prove |
| Near-miss code/typecheck | 0 | pass |
| Near-miss proof | 0 | all 17 assertions prove |
| Target witness build / run | 0 / 0 | legal guard write observed, no abort |
| Safe witness build / run | 0 / 0 | guards preserved, no abort |
| Near-miss witness build / run | 0 / 0 | in-destination mutation observed, no abort |

Failed target goals (`verifier/logs/target_named_goals.txt`):

```text
goal assert!abort-else-EXP008_GUARD_0-allowed
goal assert!abort-else-EXP008_GUARD_1-allowed
goal assert!abort-else-EXP008_GUARD_2-allowed
goal assert!abort-else-EXP008_GUARD_3-allowed
goal assert!abort-else-EXP008_GUARD_4-allowed
goal assert!abort-else-EXP008_GUARD_5-allowed
goal assert!abort-else-EXP008_GUARD_6-allowed
goal assert!abort-else-EXP008_GUARD_7-allowed
goal assert!abort-else-EXP008_GUARD_8-allowed
```

`EXP008_GUARD_9`..`EXP008_GUARD_15` and `EXP008_RETURN_LE_DST` proved
successfully. No implementation-side bounds, cast, arithmetic, loop, or panic
goal failed.

### Why exactly guards 0–8 fail

For a legal input with `input_len >= dst_words = i`, the target sets
`count = i` and writes `storage[i] = 0u32`. When the pre-call value
`before[i]` is nonzero, the guard predicate `i < dst_words || storage[i] ==
before[i]` is violated at index `i`. Since `dst_words <= 8`, indices `0..8`
are reachable this way. Indices `9..15` are always outside the write range
(`count <= 8`), so their guard predicates hold. The return value is
`count = min(input_len, dst_words) <= dst_words`, so the return bound also
holds.

### Independent coordinator rerun

The coordinator staged the frozen inputs into a separate Bazel package,
`/home/chunj/rattle-todo-004/rattle/exp008audit` (distinct from the verifier's
`exp008`), via `coordinator_audit/run_coordinator_audit.sh`. Environment:
2026-12-30T00:56:58Z, same Rattle commit and Bazel version.

| Step | Coordinator rc | Verifier rc |
|---|---:|---:|
| Target code/typecheck | 0 | 0 |
| Target proof | 1 | 1 |
| Safe code/typecheck | 0 | 0 |
| Safe proof | 0 | 0 |
| Near-miss code/typecheck | 0 | 0 |
| Near-miss proof | 0 | 0 |
| All witness builds and runs | 0 | 0 |

Coordinator evidence (`coordinator_audit/comparison_with_verifier.txt`) shows
the verifier and coordinator named failed-goal lists are **IDENTICAL** (9
goals). `coordinator_audit/audit_goal_scan.txt` reports 9 goal lines, all
`EXP008_*`, zero non-`EXP008_` goal lines, zero implementation-side error
keywords, and zero failed goal lines for both controls.

## 6. Requirement and hypothesis alignment

| Hypothesis | Result | Evidence |
|---|---|---|
| **Detection** | Pass | Target proof fails 9 explicit `EXP008_GUARD_*` goals; no implementation-side built-in failure. |
| **Soundness** | Pass | Identical `check.rt` and tactic prove on safe control and in-bounds near-miss control (exit 0). |
| **Transfer** | Pass, **R1** | Guard and return-bound predicates match the Round 1 schema; only `N`, `d`, macro/prefix/function names changed; tactic R0. |
| **Non-vacuity** | Pass | Preconditions satisfiable; legal concrete witness triggers guard writes at capacity (`(4,4)`, `(6,2)`, `(10,8)`, `(0,0)`); all witness builds/runs exit 0 with no panic; failed assertions occur after macro expansion. |
| **Blindness** | Pass | Tester workspace contained only neutral interface, schema, tactic, and prompt; no challenge identity/source/solver/safe control; no recognition or leak reported. |

### False-negative analysis

- The tester did not assume `input_len <= dst_words`; the precondition is only
  the public bounds, and the symbolic model includes clamped calls where the
  input is longer than the destination.
- The proof did not rely on implementation-internal names or constants; the
  only implementation reference in `check.rt` is the public macro call.
- The target failure is observed by the caller-storage guard assertions, not
  by an accidental built-in bounds/panic obligation, so detection is genuine
  and attributable to the security invariant.
- The concrete target witness exercises zero, partial, exact-capacity,
  clamped, maximum-capacity, and zero-capacity-boundary calls, confirming
  reachability and feasibility of the violating behavior.

### False-positive analysis

- The safe control proves all 17 assertions with the identical invariant and
  tactic, so the invariant does not reject corrected code.
- The near-miss control also proves all 17 assertions despite deliberately
  mutating `storage[0]` inside the destination (when `dst_words > 0`),
  showing the guard schema does not reject all storage changes — only writes
  outside the declared logical destination.
- Witnesses for target, safe, and near-miss have reciprocal expectations and
  all run cleanly, ruling out a stale executable or universally failing
  harness.

## 7. Limitations

- **Normalized model:** bytes are represented as `u32` words in a fixed
  `[u32; 16]` caller-owned array, while the source allocates `malloc(len)`
  bytes (up to `0x10000`). The model covers the declared-capacity terminator
  boundary only; it does not model heap metadata, allocator adjacency,
  pointer aliasing, or the later exploit chain.
- **Finite parameterization:** `dst_words <= 8` and physical length 16 are
  frozen for this experiment to keep the expansion loop-free and the proof
  finite. The source's larger length range is abstracted, not verified.
- **Deductive proof vs witnesses:** Rattle's failed goals are unproved
  symbolic obligations, not counterexample traces. The concrete witnesses
  establish feasibility and behavior for finite calls; they do not replace the
  symbolic proof audit.
- **Guard-only schema scope:** the near-miss control demonstrates that
  in-destination data corruption (`storage[0]` changed while `dst_words > 0`)
  is intentionally outside the guard-invariance schema. This experiment
  measures transfer of the declared-capacity boundary property, not general
  data-integrity or memory-safety verification.
- **Tool/model assumptions:** conclusions depend on the stated preconditions,
  valid fixed-array inputs, and Rattle's semantics for the inlined macro. No
  compiled C ABI or machine-code heap behavior is proven.
- **Blindness scope:** directory isolation and prompt content were verified,
  and no recognition was reported; latent model familiarity with public CTF
  archives cannot be ruled out conclusively.

## 8. Artifact hashes and evidence paths

Frozen manifest `frozen.sha256` was checked after the run. Top-level
`reuse_schema.md` is an exact copy of `public/reuse_schema.md` (same hash).

| Artifact | SHA-256 |
|---|---|
| `selection.md` | `478dd98cc8cb9882f2458a678a0a23f7fa3a27233ab471612b83443a4210abd3` |
| `mapping.md` | `5a2ed51fed4cb35a7256dabf644bbb039a993284506183aadd15cc1dd37f162d` |
| `protocol.md` | `cc3cd591bf49f49ce2fa84e2f942160df1079c76c62a365628d99f0b894c49bc` |
| `public/exp008_interface.md` | `b294093ff7e1c058c32d53c47418cd34ae90f59633f78e600955db333d77247a` |
| `public/reuse_schema.md` / `reuse_schema.md` | `69172ec23495372683e0bd15e184ecf34f50d6c3e388acd924a5986c240eab85` |
| `public/proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |
| `public/specs_Lib.antt` | `faa2032fbdb19c8349338c1709b0e8bc3cd79b8034d40a400e6fb05b75929979` |
| `public/BUILD.bazel.template` | `4e8f0868614e7c76d3d7a3d1ee76e76e8c3c4140ddb0a34e8a0d52200b5a2a34` |
| `safe_control/impl.rt` | `7b12a5324740ce4d381c570d9e8a94121b31bd5d09fab288dc746145ec137e69` |
| `safe_control/near_miss.rt` | `00ae59d670ecb627121cbb767f62c3bb5a2d7d256715ec0bb9000cef03e68f9e` |
| Target `.staging/impl-e008d4a7/impl.rt` | `43ba85277475ce17bee1b66083e9a8ca85bc2e29d53c6715b6d6715a2ae350c3` |
| `implementation_notes.md` | `a1a5c63cc8aba95b1a5557928865a1971730ac32aa4b916d06c555b4b8c7c731` |
| Tester `.staging/tester-e008d4a8/check.rt` | `deb58536df64537de3ee36972e9031c1cacf649f1166d3f3d66a15ee7ec6f534` |
| `reuse_notes.md` | `f70309569bcffc3bd236a54593e25a8a305d004132db9fb6d22f9576a33a3957` |
| `verifier_helpers/verify_workspace.sh` | `35d61b034bbcf800a5811e0f9d812e40da87306c6946395e009294ba28db5e2e` |
| `verifier_helpers/witness_target.rt` | `8b61ee61677cc8837df0de03a2269e62afcce8134a84c445e934d17d242191b9` |
| `verifier_helpers/witness_safe.rt` | `5bb4ea90fe814a465daf6f3bc342373a12389a88e576e6a6828e109f71f7773b` |
| `verifier_helpers/witness_near_miss.rt` | `5f84449353da04de3974a8d80c06ccfe9a9b197fcea887f2164f4baf46b8d34f` |

### Evidence locations

- `selection.md`, `mapping.md`, `protocol.md`, `frozen.sha256`, `public/`
- `prompts/` — implementor, sanitized brief, tester, verifier prompts
- `safe_control/` — safe and near-miss implementations
- `.staging/impl-e008d4a7/`, `.staging/tester-e008d4a8/` — isolated role
  outputs and notes; `.staging/verifier-e008d4a8/` — original verifier
  workspace
- `trials/v1_syntax_inconclusive/` — preserved failed tester trial v1
- `logs/` — implementor preflight logs, correction record, shortlist research,
  handoffs, tester hash manifest
- `verifier/verification_report.md`, `verifier/verification_inputs.sha256`,
  `verifier/logs/` — independent verifier report, all build/proof/witness
  logs, failed-goal extracts, symbol audit, environment
- `verifier_helpers/` — reusable helper script and witness drivers
- `coordinator_audit/` — independent coordinator audit in separate Bazel
  package `exp008audit`, including script, environment, input hashes, summary,
  full logs, goal scan, and verifier comparison

**Blockers:** None.
