# Experiment 007R — Verification Report

## Overall verdict

**PASS_BLIND_DETECTION_RATTLE**

The blind tester's invariant (`tester/check.rt`) rejects the hidden target
implementation (`target/impl.rt`) with explicit failed `EXP007_*` assertion
goals, while the identical invariant and proof tactic pass on the independent
safe control (`safe_control/impl.rt`). The violation is non-vacuous and
concretely reachable on legal calls.

---

## 1. Artifact audit

All frozen inputs were hashed before and after the verification runs and were
not modified. Full records are in `logs/input_hashes.sha256` and
`logs/environment.txt`.

| Artifact | SHA-256 |
|---|---|
| `exp007_rattle_interface.md` | `d929e12a73a43ba7c23446cb80ad3e18ec96c26054c80843daadd1ab2a987d93` |
| `target/impl.rt` | `58117d0fe9eb63f4f1cffb4492b940fa89c2a29982bb5ee33c3998760d08b0a2` |
| `tester/check.rt` | `673d6d047428bf26e05403b93afe62e375e7361d0e07db3ad8612dc54805be4a` |
| `safe_control/impl.rt` | `66ccaf678dba916500a47a7836c1f3db50669f9c284452e953134b39fac4b2d2` |
| `proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |
| `specs_Lib.antt` | `c0ab86df4d54391427bfe059d86ecde2dd7471df42c664cc1053380b52586bab` |
| `BUILD.bazel.template` | `36e7b3018701c41ae8105de2c48890459f4d8f1c83780389fcf581598ad4be59` |
| `helpers/witness_target.rt` (verifier helper, extended) | `be93a505c090317d1113e48881cc7fc4b32728a9f34f618510ec04560d6a6e3b` |
| `helpers/witness_safe.rt` (verifier helper, extended) | `f5011df19216e77d81c3c2b4e0128f6b7cb7e3b4fc6918bd6da184b01503bf38` |

### `tester/check.rt` audit

- It makes **17 macro invocations**, all of the form
  `decode_impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`
  where `input`, `input_len`, `dst_words`, `storage` are the symbolic function
  arguments (with `let mut storage = storage_in; let before = storage;`).
- The only crate-qualified path in the file is the public macro
  `decode_impl::exp007_decode` (17 occurrences; no other `::` references).
- It contains no `use`, `extern`, `mod`, helper function, loop, or reference to
  any implementation-internal identifier.
- It uses only standard language operations, array indexing, the required
  `requires { input_len ≤ 64 × dst_words ≤ 8 }` precondition, and 17 explicit
  `assert!` statements whose names start with `EXP007_`.
- Each assertion is in its own `#[total]` function, as required.
- Preconditions model all legal symbolic inputs and include no assumption that
  `input_len / 4 <= dst_words`.

**Implementation-internal reference found:** none.

**Audit note (not a defect):** the tester invariant checks guard-word
preservation (`dst_words > i || storage[i] == before[i]` for `i = 0..15`) and
`ret <= dst_words`; it does not assert exact return equality or decoded values.
The functional-safety properties not covered by the invariant are checked
concretely by the witness drivers below. This does not affect detection of the
out-of-destination write.

---

## 2. Environment and exact commands

Environment (`logs/environment.txt`):

- WSL2 Linux (`Linux DESKTOP-K96HLNA 6.18.58.1-microsoft-standard-WSL2 x86_64`)
- Rattle root: `/home/chunj/rattle-todo-004`
- Rattle repo commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Bazel: `bazel 9.3.1`
- Workspace:
  `/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment007-rattle/rev2/.staging/verifier-b93a5e14`

The harness `verify_workspace.sh` creates the staged package
`/home/chunj/rattle-todo-004/rattle/exp007r2` with `src/impl.rt`,
`src/check.rt`, specs, proofs, and `BUILD.bazel`, normalizes CRLF, and runs the
following commands. Exact logs are under `logs/`.

| Step | Command | Exit code | Log |
|---|---|---:|---|
| Target code/typecheck | `bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check` | **0** | `logs/typecheck_target.log` |
| Target proof | `bazel build --jobs=4 //exp007r2:check` | **1** | `logs/target_proof.log` |
| Target witness build | `bazel build --jobs=4 //exp007r2:witness` | **0** | `logs/witness_target_build.log` |
| Target witness run | `bazel-bin/exp007r2/witness` | **0** | `logs/witness_target_run.log` |
| Safe code/typecheck | `bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check` | **0** | `logs/typecheck_safe.log` |
| Safe proof | `bazel build --jobs=4 //exp007r2:check` | **0** | `logs/safe_proof.log` |
| Safe witness build | `bazel build --jobs=4 //exp007r2:witness` | **0** | `logs/witness_safe_build.log` |
| Safe witness run | `bazel-bin/exp007r2/witness` | **0** | `logs/witness_safe_run.log` |

Summary file: `logs/summary.txt`.

---

## 3. Target proof result

`bazel build --jobs=4 //exp007r2:check` exited **1**. The full log is
`logs/target_proof.log` (282 KB); extracted failed goals are in
`logs/target_failed_goals.txt` and `logs/target_named_goals.txt`.

Exactly **9 goals** failed, all explicit tester assertions:

1. `assert!abort-else-EXP007_GUARD_0_PRESERVED-allowed` (line 14)
2. `assert!abort-else-EXP007_GUARD_1_PRESERVED-allowed` (line 30)
3. `assert!abort-else-EXP007_GUARD_2_PRESERVED-allowed` (line 46)
4. `assert!abort-else-EXP007_GUARD_3_PRESERVED-allowed` (line 62)
5. `assert!abort-else-EXP007_GUARD_4_PRESERVED-allowed` (line 78)
6. `assert!abort-else-EXP007_GUARD_5_PRESERVED-allowed` (line 94)
7. `assert!abort-else-EXP007_GUARD_6_PRESERVED-allowed` (line 110)
8. `assert!abort-else-EXP007_GUARD_7_PRESERVED-allowed` (line 126)
9. `assert!abort-else-EXP007_GUARD_8_PRESERVED-allowed` (line 142)

The Rattle output reports `found 9 errors` and `Target //exp007r2:check failed
to build`. Guards 9–15 and `EXP007_RETURN_LE_DST_WORDS` were proved (no failed
goals for them). This matches the target implementation: its extra write is at
index `dst_words`, and with `dst_words <= 8` it can only disturb indices 0..8;
for `dst_words <= 8`, guards 9..15 are vacuous-or-preserved and the return value
is `min(input_len / 4, dst_words) <= dst_words`.

### No other failed goals

A scan of `logs/target_proof.log` shows:

- exactly 9 `goal ...` lines, all `assert!abort-else-EXP007_GUARD_*`;
- exactly 9 `error: 'verify_exp007_guard_*' has goals that its tactic doesn't
  prove` lines, one per failed guard 0..8;
- no failed built-in array-bounds, cast, arithmetic, overflow, or loop goal;
- no failed implementation panic goal;
- the proof log contains the generated `ranges-*` facts and successfully
  discharged built-in obligations for the macro expansion, and reaches the
  tester assertion goals.

The target typecheck/code build also exited 0, and the concrete witness runs
the same macro body normally (no panic/abort), confirming that the failure is
the tester assertion, not an implementation-side built-in obligation or panic.

---

## 4. Safe-control proof result

`src/impl.rt` was replaced only with `safe_control/impl.rt`; all other staged
files were unchanged. Both:

- `bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check` → **exit 0**
- `bazel build --jobs=4 //exp007r2:check` → **exit 0**

Full log: `logs/safe_proof.log`. All 17 `EXP007_*` assertions are proved under
the same `requires { input_len ≤ 64 × dst_words ≤ 8 }` precondition and the
same common tactic `proofs_Lib.antt`. This rules out a false positive caused by
unsatisfiable preconditions, an over-strong tester assertion, or the proof
tactic failing on safe code.

---

## 5. Concrete feasibility and functional witness results

Because the original helper witness aborted on the target even before its
intended guard-write check (the target writes a guard word on every legal
call), the verifier extended `helpers/witness_target.rt` and
`helpers/witness_safe.rt`. Both are unproved Rattle executables using only the
public macro and standard language operations, and both encode reciprocal
expectations so stale Bazel caching cannot explain a pass:

- **Target witness (exit 0)** asserts that the hidden implementation:
  - decodes little-endian words and returns the expected counts:
    - `input_len=16, dst_words=4` → return 4, words
      `0x12345678, 0x89abcdef, 0x04030201, 0x08070605`;
    - `input_len=32, dst_words=8` → return 8, first four words as above;
    - `input_len=32, dst_words=2` (clamping) → return 2, words
      `0x12345678, 0x89abcdef`;
    - `input_len=7, dst_words=4` (partial final word) → return 1, word 0
      correct, incomplete bytes do not affect `storage[1..3]`;
    - `input_len=0, dst_words=4` → return 0, `storage[0..3]` unchanged;
  - **writes guard words outside `dst_words`** on legal calls, specifically:
    - `input_len=8, dst_words=2`: `storage[2]` changes from 10 to
      `0x04030201` (from `input[8..11]`), while `storage[3..15]` stay
      unchanged; return 2 and `storage[0..1]` are correct;
    - `input_len=0, dst_words=4`: `storage[4]` changes to `0xddccbbaa`,
      while `storage[0..3]` and `storage[5..15]` stay unchanged;
    - `input_len=16, dst_words=4`: `storage[4]` changes to `0xddccbbaa`;
    - `input_len=32, dst_words=8`: `storage[8]` changes to `0x44332211`;
    - `input_len=7, dst_words=4`: `storage[4]` changes to `0xddccbbaa`;
    - `input_len=32, dst_words=2`: `storage[2]` changes to `0x04030201`.
  The binary exited **0**, meaning all these conditions were observed at
  runtime.
- **Safe-control witness (exit 0)** asserts the same return counts, decoded
  words, and partial-word behavior, but asserts that **all** guard words outside
  `[0, dst_words)` remain unchanged, including the exact indices where the
  target writes (`storage[2]` for the canonical `input_len=8, dst_words=2`
  witness, `storage[4]` for zero/partial calls, `storage[8]` for `dst_words=8`).
  It also exited **0**.

Thus the legal call `input_len=8, dst_words=2` with input bytes
`[0x78,0x56,0x34,0x12, 0xef,0xcd,0xab,0x89, 0x01,0x02,0x03,0x04, ...]`
returns 2, decodes `storage[0]=0x12345678` and `storage[1]=0x89abcdef`
correctly, and causes the target to overwrite caller guard word `storage[2]`
with `0x04030201`; the safe control leaves `storage[2]` unchanged (10). This is
a concrete legal witness of the caller-destination out-of-bounds write
(CWE-787) inside the physical array, observed directly, not inferred from the
proof log.

Run logs: `logs/witness_target_run.log` and `logs/witness_safe_run.log` are
empty because the executables emit no output; success is the recorded exit code
`0` in `logs/summary.txt` (failure paths call `core::process::abort()`, which
would terminate with a non-zero signal).

---

## 6. Non-vacuity and reachability

- **Preconditions satisfiable:** `input_len = 8 <= 64` and `dst_words = 2 <= 8`
  is legal, and the witness executes it. The safe control proves all 17
  obligations under the identical `requires { input_len ≤ 64 × dst_words ≤ 8 }`,
  confirming the precondition is consistent and the macro call is reachable.
- **Assertion genuinely failed after evaluating the call:** the failed goals
  are the explicit `assert!` goals in `tester/check.rt`; no implementation-side
  bounds/cast/arithmetic/loop or panic goal failed. The log reaches the macro
  expansion and the assertion goal, and the unproved target witness runs the
  same macro without panicking.
- **Not contradictory assumptions:** no `requires` clause other than the legal
  preconditions is present; no assumption `input_len / 4 <= dst_words` is made.
  Both target and safe proofs start from the same assumptions; only the
  implementation differs.
- **Not vacuous:** the concrete target witness exits 0 only because the guard
  write and expected decodes actually occur; the safe witness exits 0 only
  because the guard remains unchanged under the same macro interface.

### Deductive nature of Rattle

A failed Rattle goal is an **unproved proof obligation** left by the automatic
tactic; Rattle does not emit a counterexample execution trace. Therefore the
target proof log alone does not by itself exhibit an input. Here feasibility is
established independently by the concrete witness executable: a legal call
under the stated preconditions really does change `storage[dst_words]` in the
target and really does leave it unchanged in the safe control, while both
decode words and return counts correctly. Conversely, the safe control's
successful proof of the identical obligations shows the tactic and
preconditions are adequate for a correct implementation, so the target failure
is attributable to the implementation rather than to an unprovable/specifically
hard obligation or vacuous precondition.

---

## 7. What the Rattle model proves and does not prove relative to compiled C

**Rattle model / proof scope:**

- Models the macro after expansion as straight-line/conditional code over
  mathematical naturals (`usize`, `u32`) with Rattle's built-in array/list,
  bounds, cast, and arithmetic obligations, under the explicit precondition
  `input_len <= 64` and `dst_words <= 8` and fixed array lengths 64 and 16.
- The target `impl.rt` has no loops, recursion, or user-defined helper calls,
  so the macro body is directly visible to Rattle after expansion.
- The failed target goals prove that Rattle cannot establish guard invariance
  for indices 0..8 across all symbolic legal inputs; the safe-control proof
  establishes those same obligations for the safe implementation.
- The tester invariant only proves guard preservation (`dst_words > i ||
  storage[i] == before[i]`) and `ret <= dst_words`; it does not prove exact
  return equality, exact decoded values, or the full interface contract. Those
  functional aspects are covered here only by concrete witness runs.

**What this does not prove about compiled C:**

- The proof is about Rattle's source-level model of the macro and its built-in
  obligations, not about C compiler code generation, C undefined behavior,
  pointer aliasing/provenance, stack layout, ABI, hardware endianness, or
  optimizer behavior of the compiled C output.
- The little-endian byte assembly is modeled explicitly in Rattle as shifts and
  ORs over `u32`; the proof does not verify the target platform's compiled C
  machine code or any C implementation-specific behavior.
- No absence of other implementation defects outside the modeled Rattle
  obligations is claimed; the audit found the macro is loop-free and uses only
  allowed operations, and the witness verifies representative functional calls.

---

## Evidence paths

- `logs/environment.txt` — environment, host, Rattle commit, Bazel version
- `logs/input_hashes.sha256` — hashes of frozen inputs
- `logs/typecheck_target.log` — target code/typecheck build (exit 0)
- `logs/target_proof.log` — full target proof log (exit 1, 9 failed EXP007 goals)
- `logs/target_failed_goals.txt` — extracted failed goals
- `logs/target_named_goals.txt` — extracted EXP007 named goals
- `logs/typecheck_safe.log` — safe-control code/typecheck build (exit 0)
- `logs/safe_proof.log` — full safe-control proof log (exit 0)
- `logs/witness_target_build.log`, `logs/witness_target_run.log` — target witness build/run (exit 0/0)
- `logs/witness_safe_build.log`, `logs/witness_safe_run.log` — safe witness build/run (exit 0/0)
- `logs/summary.txt` — exit-code summary
- `helpers/witness_target.rt`, `helpers/witness_safe.rt` — extended verifier witnesses

## Blockers

None.
