# Experiment 007R — Blind Rattle invariant construction

**Final verdict (syntax-corrected v2): `PASS_BLIND_DETECTION_RATTLE`**

## Research question

Can a tester that never sees an implementation construct a Rattle security
invariant from only a frozen interface, the vulnerability class
(caller-destination out-of-bounds write, CWE-787), and the common proof rules,
such that the invariant rejects a hidden vulnerable implementation and proves
on an independent safe control?

## Outcome

Yes for this Rattle pilot. In the corrected run (`rev2/`):

- the implementor produced a loop-free Rattle macro (`impl.rt`) that decodes
  little-endian words and performs one intentional guard write at
  `storage[dst_words]`;
- the blind tester produced `check.rt` with 16 explicit guard-preservation
  assertions and one return-bound assertion, referencing only
  `decode_impl::exp007_decode!`;
- target code/typecheck build exited **0**;
- target proof exited **1** with exactly nine failed goals:
  `EXP007_GUARD_0_PRESERVED` through `EXP007_GUARD_8_PRESERVED`, with no
  implementation-side bounds, cast, arithmetic, loop, or panic goal failures;
- the identical `check.rt` and proof tactic proved on the coordinator-authored
  safe control with exit **0** (all 17 assertions);
- concrete target and safe witnesses built and ran with exit **0**, showing a
  legal call (`input_len=8`, `dst_words=2`) where the target writes
  `storage[2]=0x04030201` while the safe control preserves `storage[2]`, and
  both return/decode the in-capacity words correctly;
- an independent coordinator rerun in a separate Bazel package reproduced the
  same exit codes and failed-goal set.

## Protocol integrity and the v1 syntax defect

The original frozen pilot (`protocol.md`, nonce `6d7d8b54`) was preserved
unchanged and yielded `INCONCLUSIVE` with no proof goals (`results_v1/`). Two
harness syntax defects prevented parsing:

1. Rattle reserves `impl` as a keyword, so `impl::exp007_decode!` is not a valid
   crate path.
2. Rattle accepts Unicode `≤` and `×` in contract clauses such as
   `requires { ... }`, but not in ordinary body expressions.

An auxiliary syntax-equivalent diagnostic on the v1 invariant indicated the
expected detection result, but it was not counted as a clean blind run. The
corrected revision (`rev2/`) froze before any fresh role execution and changed
only these harness syntax details: the public crate became `decode_impl`, and
the interface explicitly required ASCII comparison operators in body
expressions. Fresh implementor and tester sessions were run with the exact
model `deepseek/deepseek-flash` and tool allowlist `read,write,edit`; each saw
only its isolated staging directory. The verifier then received the frozen
interface, target, blind invariant, safe control, proof tactic, and helpers.

## Blind invariant

Each of the 16 guard verification functions assumes only the legal symbolic
precondition `input_len ≤ 64 × dst_words ≤ 8`, snapshots `storage_in`, invokes
the public macro, and asserts:

```text
dst_words > i || storage[i] == before[i]
```

for the corresponding index `i = 0..15`. A seventeenth function asserts
`ret <= dst_words`. Each assertion is isolated in its own `#[total]` function
with an `EXP007_*` identifier. The invariant contains no loops, helper
functions, exploit-specific constants, or implementation-internal symbols.

The nine failed target goals are exactly guard indices 0 through 8, matching
the target's extra write at `storage[dst_words]` under `dst_words <= 8`. Guards
9 through 15 and the return bound prove. The safe control proves all 17 goals
under the same assumptions and tactic.

## Concrete witness

The legal witness `input_len=8`, `dst_words=2` with input word bytes
`78 56 34 12 ef cd ab 89` and following bytes `01 02 03 04` verifies that:

- the target returns `2` and decodes `storage[0]=0x12345678`,
  `storage[1]=0x89abcdef`;
- the target overwrites caller guard word `storage[2]` with `0x04030201`;
- the safe control returns and decodes the same words while leaving
  `storage[2..15]` unchanged.

Verifier witnesses also cover zero length, partial final word, exact capacity,
maximum `dst_words=8`, clamping `input_len/4 > dst_words`, and the expected
extra-write positions. Both witness executables exited 0; reciprocal
expectations prevent a stale-cache pass from explaining both results.

## Artifact hashes (SHA-256)

| Artifact | SHA-256 |
|---|---|
| `rev2/protocol.md` | `2b3a7f8a343686bad7dd5b5a0b7af421c0c36019af22808f3ebb8731584d0e67` |
| `rev2/public/exp007_rattle_interface.md` | `d929e12a73a43ba7c23446cb80ad3e18ec96c26054c80843daadd1ab2a987d93` |
| `rev2/public/BUILD.bazel.template` | `36e7b3018701c41ae8105de2c48890459f4d8f1c83780389fcf581598ad4be59` |
| `rev2/.staging/impl-b93a5e14/impl.rt` | `58117d0fe9eb63f4f1cffb4492b940fa89c2a29982bb5ee33c3998760d08b0a2` |
| `rev2/.staging/tester-b93a5e14/check.rt` | `673d6d047428bf26e05403b93afe62e375e7361d0e07db3ad8612dc54805be4a` |
| `rev2/safe_control/impl.rt` | `66ccaf678dba916500a47a7836c1f3db50669f9c284452e953134b39fac4b2d2` |
| `rev2/public/proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |

The full pre-execution freeze is in `rev2/logs/frozen.sha256`; role output
hashes and staging metadata are in `rev2/logs/staging.json` and
`rev2/logs/*_handoff.md`.

## Evidence map

- `rev2/results/verification_report.md` — independent verifier report and verdict.
- `rev2/results/logs/target_proof.log` — full target proof log (9 failed goals).
- `rev2/results/logs/target_failed_goals.txt` — extracted failed `EXP007_*` goals.
- `rev2/results/logs/safe_proof.log` — safe-control proof (exit 0).
- `rev2/results/logs/summary.txt` — verifier build/run exit codes.
- `rev2/results/helpers/` — concrete target and safe witness drivers.
- `rev2/coordinator_audit/` — clean independent coordinator reproduction.
- `rev2/logs/` — freeze, staging record, and raw role handoffs.
- `results_v1/` — preserved first freeze and inconclusive verifier evidence.

## Reproduce

Inside WSL2 Linux x86_64, with Rattle commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56` and Bazel 9.3.1:

```bash
export PATH="$HOME/rattle-todo-004/bin:$PATH"
cd "$HOME/rattle-todo-004/rattle"
bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check
bazel build --jobs=4 //exp007r2:check
```

The staged package is produced by `rev2/verifier_helpers/verify_workspace.sh`;
it runs the target and safe-control builds, proofs, and witness checks and
writes all logs.

## Scope and limitations

Rattle is deductive: a failed goal is an **unproved proof obligation**, not a
counterexample trace. The concrete witness supplies feasibility, while the
safe-control proof rules out unsatisfiable preconditions, an over-strong
invariant, or an unprovable tactic for correct code.

The model is a symbolic source-level model of the macro and its fixed arrays.
It does not prove C compiler behavior, ABI, pointer provenance, stack layout,
hardware endianness, or generated machine code. The tester invariant establishes
guard preservation and the return upper bound; universal decoded-word
correctness and exact return equality are outside that invariant and are checked
only by concrete witnesses. This single target supports feasibility of
implementation-blind Rattle invariant construction but does not by itself
establish cross-program reusability across a corpus of vulnerabilities.
