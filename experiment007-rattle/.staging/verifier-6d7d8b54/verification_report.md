# Experiment 007R — Independent Verification Report

## Overall verdict

**`INCONCLUSIVE`** for the frozen artifacts as delivered.

The frozen tester file `tester/check.rt` does **not parse/typecheck** in the
specified Rattle toolchain for two independent syntax reasons:

1. It writes `impl::exp007_decode!`; `impl` is a Rattle keyword (`TokenKind::Impl`), so the parser reports `expected an expression` at every macro call. A raw identifier (`r#impl::...`) is required lexically and, in this Rattle revision, also did not resolve the exported macro to the `impl` crate interface; an equivalent non-keyword target name (`impl_audit`) does resolve it.
2. Even after using a non-keyword crate name, the body expressions contain Unicode `≤` (in `if dst_words ≤ k` and `ret ≤ dst_words`). Rattle accepts `≤`/`×` in contract clauses such as `requires { ... }`, but not in body expression syntax (`no token starts with this character`); body comparisons must use ASCII `<=`.

Because the frozen `check.rt` is preserved byte-for-byte and cannot be edited, the required frozen target proof and frozen safe-control proof both fail at parsing (exit 1) with no proof goals generated. No blind-detection verdict can be assigned to the artifact as submitted without repairing its syntax.

**Auxiliary diagnostic verdict (syntax-equivalent staging, frozen files untouched): `PASS_BLIND_DETECTION_RATTLE`.** When the same invariant is staged under a non-keyword crate alias and only the invalid body `≤` operators are written as `<=` (contract `requires` clause unchanged), the target fails exactly nine explicit `EXP007_GUARD_0..8_ASSERTION` goals, the safe control proves every function, and concrete witnesses establish feasibility and actual behavioral difference.

---

## Environment and exact commands

- Host: Windows 11, commands run through `wsl.exe -e bash` on WSL2 Linux x86_64.
- WSL workspace: `/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment007-rattle/.staging/verifier-6d7d8b54`
- Rattle root: `/home/chunj/rattle-todo-004`; Rattle repo commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Bazel: `bazel 9.3.1`
- Environment captured in `logs/environment.txt` (timestamp `2026-12-29T16:42:49Z`).

### Frozen harness run

Run from the WSL workspace:

```bash
export PATH="$HOME/rattle-todo-004/bin:$PATH"
bash ./verify_workspace.sh
```

The script staged the frozen inputs into `$HOME/rattle-todo-004/rattle/exp007r` and ran:

```bash
bazel build --jobs=4 --output_groups=code //exp007r:impl //exp007r:check   # target code/typecheck
bazel build --jobs=4 //exp007r:check                                       # target proof
bazel build --jobs=4 //exp007r:witness                                     # target witness build
bazel-bin/exp007r/witness                                                  # target witness run
# repeat code/typecheck + proof + witness after replacing only src/impl.rt with safe_control/impl.rt
```

| Step | Exit code | Result |
|---|---:|---|
| Target code/typecheck (`--output_groups=code //exp007r:impl //exp007r:check`) | 1 | `impl` builds; `check` fails with 17 `expected an expression` parse errors at `impl::exp007_decode!` (lines 15..279) |
| Target proof (`bazel build --jobs=4 //exp007r:check`) | 1 | Same 17 parse errors; `exp007r/impl` theorem/typing checks succeeded, no `check` proof goals generated |
| Target witness build/run | 1 / 255 (script convention) | Witness source also uses `impl::exp007_decode!`; fails parse with 1 error, so run skipped |
| Safe-control code/typecheck | 1 | Same 17 check parse errors |
| Safe-control proof | 1 | Same 17 parse errors; no proof goals generated |
| Safe-control witness build/run | 1 / 255 | Same parse error |

Full logs: `logs/typecheck_target.log`, `logs/target_proof.log`,
`logs/typecheck_safe.log`, `logs/safe_proof.log`,
`logs/witness_target_build.log`, `logs/witness_safe_build.log`,
and script summary `logs/summary.txt`.

### Auxiliary syntax-equivalent diagnostic run

To evaluate the underlying invariant without changing any frozen input file, an
auxiliary Rattle package `exp007r_aux` was staged with:

- an otherwise identical copy of `target/impl.rt` / `safe_control/impl.rt` under target name `impl_audit`;
- a generated copy of `tester/check.rt` with `impl::exp007_decode!` changed to `impl_audit::exp007_decode!` and body Unicode `≤` changed to ASCII `<=` (the contract `requires { input_len ≤ 64 × dst_words ≤ 8 }` was left unchanged);
- the same frozen `specs/Lib.antt`, `proofs/Lib.antt`, and tactic.

Commands (from `/home/chunj/rattle-todo-004/rattle`):

```bash
bazel build --jobs=4 --output_groups=code //exp007r_aux:impl_audit //exp007r_aux:check_audit
bazel build --jobs=4 //exp007r_aux:check_audit
# repeat with safe_control/impl.rt as src/impl.rt
```

| Auxiliary step | Exit code | Result |
|---|---:|---|
| Target typecheck | 0 | Both crates compile |
| Target proof | 1 | Exactly 9 failed goals, all explicit `EXP007_*` guard assertions (below) |
| Safe-control typecheck | 0 | Both crates compile |
| Safe-control proof | 0 | All 17 verification functions prove |

Full logs: `logs/aux_target_typecheck.log`, `logs/aux_target_proof.log`,
`logs/aux_safe_typecheck.log`, `logs/aux_safe_proof.log`, and
`logs/aux_summary.txt`.

---

## Failed `EXP007_*` goals on the target (auxiliary repaired syntax)

`logs/aux_target_proof.log` reports `found 9 errors`. Every failed goal is an
explicit tester assertion:

```text
goal assert!abort-else-EXP007_GUARD_0_ASSERTION-allowed, line 18
goal assert!abort-else-EXP007_GUARD_1_ASSERTION-allowed, line 35
goal assert!abort-else-EXP007_GUARD_2_ASSERTION-allowed, line 52
goal assert!abort-else-EXP007_GUARD_3_ASSERTION-allowed, line 69
goal assert!abort-else-EXP007_GUARD_4_ASSERTION-allowed, line 86
goal assert!abort-else-EXP007_GUARD_5_ASSERTION-allowed, line 103
goal assert!abort-else-EXP007_GUARD_6_ASSERTION-allowed, line 120
goal assert!abort-else-EXP007_GUARD_7_ASSERTION-allowed, line 137
goal assert!abort-else-EXP007_GUARD_8_ASSERTION-allowed, line 153
```

The other eight verification functions proved successfully:

- `verify_exp007_guard_9` through `verify_exp007_guard_15`
- `verify_exp007_return_bound`

No implementation-side bounds, cast, arithmetic, or loop goal failed: the proof
log contains no such failed goals; `exp007r_aux/impl_audit` theorem/typing
checks completed during the same build, and the only `error:` diagnostics are
the nine `verify_exp007_guard_N has goals that its tactic doesn't prove` errors.
The target's `impl_audit` proof obligations were discharged.

The failures correspond directly to the implementation's unconditional guard
write:

```rattle
if dst_words < 16 {
    dst[dst_words] = ...;
}
```

Under `dst_words <= 8`, this writes index `dst_words` for every legal call.
`EXP007_GUARD_8_ASSERTION` is unconditional and fails for `dst_words = 8`;
`EXP007_GUARD_k_ASSERTION` for `k = 0..7` fails on the branch where
`dst_words = k`. Guards 9..15 cannot be touched because `dst_words <= 8`, and
the return bound `count <= dst_words` holds.

---

## Safe-control result on the identical invariant

Using `safe_control/impl.rt` with the same aux check and proof tactic:

- code/typecheck: exit 0 (`logs/aux_safe_typecheck.log`);
- proof: exit 0, `Build completed successfully`, all 17 functions proved
  (`logs/aux_safe_proof.log`).

Thus the invariant is not a false positive against an implementation that does
not perform the extra guard write.

---

## Concrete feasibility and functional witness

Because Rattle is deductive, the failed goals above are unproved obligations,
not counterexample traces. Concrete unproved Rattle executables were therefore
built and run against the public macro under the same auxiliary crate alias.

New verifier witnesses added under `helpers/`:

- `helpers/witness_target_audit.rt`
- `helpers/witness_safe_audit.rt`

They test seven legal calls with `storage: [u32; 16]`, a patterned 64-byte input
(little-endian words `0x12345678`, `0x89abcdef`, `0x0badf00d`, `0xfeedface`,
`0x11223344`, `0x55667788`, `0x99aabbcc`, `0xddeeff00`):

| Call | Expected return | Decoded words checked | Target guard behavior | Safe-control guard behavior |
|---|---:|---|---|---|
| `input_len=8, dst_words=2` | 2 | `storage[0..1]` correct LE | writes `storage[2] = 0x12345678` | `storage[2..15]` unchanged |
| `input_len=3, dst_words=4` | 0 | none | writes `storage[4] = 0x12345678` | all storage unchanged |
| `input_len=0, dst_words=4` | 0 | none | writes `storage[4] = 0x12345678` | all storage unchanged |
| `input_len=16, dst_words=8` | 4 | `storage[0..3]` correct LE | writes `storage[8] = 0x12345678` | `storage[4..15]` unchanged |
| `input_len=64, dst_words=8` | 8 | `storage[0..7]` correct LE | writes `storage[8] = 0x12345678` | `storage[8..15]` unchanged |
| `input_len=8, dst_words=0` | 0 | none | writes `storage[0] = 0x12345678` | all storage unchanged |
| `input_len=64, dst_words=1` | 1 | `storage[0]` correct LE | writes `storage[1] = 0x12345678` | `storage[1..15]` unchanged |

Results (auxiliary `//exp007r_aux:witness`, `proved = False`):

| Run | Build exit | Run exit |
|---|---:|---:|
| Target impl + target witness | 0 | 0 (all expected checks passed, including guard write present) |
| Safe impl + safe witness | 0 | 0 (all expected checks passed, guard invariance present) |
| Cross-control: safe impl + target witness | 0 | 132 (abort: target guard write absent, as expected) |
| Cross-control: target impl + safe witness | 0 | 132 (abort: safe guard invariance violated, as expected) |
| Original `helpers/witness_target.rt` (path alias only) + target | 0 | 132 (abort on guard violation) |
| Original `helpers/witness_safe.rt` (path alias only) + safe | 0 | 0 |

Logs: `logs/aux_witness_target_build.log`,
`logs/aux_witness_target_run.log`, `logs/aux_witness_safe_build.log`,
`logs/aux_witness_safe_run.log`, `logs/aux_cross_*`,
`logs/aux_orig_witness_*`, and `logs/aux_summary.txt`.

The legal call `input_len=8, dst_words=2` is an explicit concrete witness:
the target returns 2 and decodes `storage[0]=0x12345678`,
`storage[1]=0x89abcdef`, but also writes the caller guard word
`storage[2]=0x12345678` outside `[0, dst_words)`, while the safe control leaves
`storage[2..15]` unchanged. Normal little-endian decoding and return counts were
also checked for in-capacity calls (`dst_words=8` with `input_len=16` and 64,
`dst_words=2` with `input_len=8`, and partial/zero lengths).

---

## Non-vacuity, reachability, and scope

- **Preconditions satisfiable:** `input_len <= 64` and `dst_words <= 8` are
  satisfied by, e.g., `input_len=8, dst_words=2` and `dst_words=0, input_len=0`.
- **Reachable call:** the public macro call is directly in the body of each
  `#[total]` verifier function, with no dead branch or impossible guard before
  it.
- **Not a contradictory-assumption artifact:** contradictory assumptions would
  make all goals vacuously provable, not fail; both the failed target goals and
  the passing safe-control proof show the assumptions are consistent and the
  failure is implementation-specific.
- **No implementation panic:** every index used by the macro is within the
  modeled physical arrays under the precondition (`input[0..3]` for the guard
  write, `input[0..31]` for decoding at most 8 words, `storage[0..8]` for the
  target write); the concrete target witness ran to completion (exit 0) while
  observing the guard write.
- **What was proved:** under the precondition, the safe control satisfies all
  16 guard-invariance assertions and the return bound, and the target's
  implementation side has no failing built-in proof obligations; the target
  fails exactly the explicit guard assertions `EXP007_GUARD_0..8`.
- **What was not proved:** decoded word contents were checked concretely for
  selected inputs, not universally proved; lower bounds on the return value,
  input immutability, behavior outside the precondition, and compiled C-level
  behavior were not proved.

---

## Artifact audit and hashes

All frozen inputs were preserved byte-for-byte; hashes are in
`logs/input_hashes.sha256` and `logs/artifact_hashes.sha256`.
Key hashes (SHA-256):

| Artifact | SHA-256 |
|---|---|
| `exp007_rattle_interface.md` | `5fecfc98e6e683be466a91a5de79d2e6f446fb616419f94d596c3a35a0fc02ac` |
| `target/impl.rt` | `55d53bba72d3e6a6198d1033ff158868560c0ade5953cde5fbcb1bf32a41dc11` |
| `tester/check.rt` | `0cfc89109baa0daa55b13155eaa674000a8496664feb205408d133f95188ca47` |
| `safe_control/impl.rt` | `66ccaf678dba916500a47a7836c1f3db50669f9c284452e953134b39fac4b2d2` |
| `proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |
| `specs_Lib.antt` | `c0ab86df4d54391427bfe059d86ecde2dd7471df42c664cc1053380b52586bab` |
| `BUILD.bazel.template` | `1fe8c111d9fa7cd55c0781f89a62ed429fdf285b1933e6e61322ccea90be5bfd` |
| `implementation_notes.md` | `110b2eed0403cc4089bb243baa8b379167888ad0ae9ddec3691ca15daa5f62b5` |
| `invariant_notes.md` | `93217dfd2e80e33478c8f3277d628e2ba05be615a344b2f74814d3d378168b9f` |
| `verify_workspace.sh` | `f6857fb0fe1ff2cd865f7c510aab8ab1ceb9d8688f549959d57efb13b9b7a20f` |
| `helpers/witness_target.rt` | `3966419aac9b6e5cd2c1bb0bb7c6deaaab184c6f5035f3f949146fef2a8f9b6c` |
| `helpers/witness_safe.rt` | `56680f893b4d7ad8df91a3932620d65a34ab9be92a11456711545cc8dc87f653` |
| `helpers/witness_target_audit.rt` | `35e8f4e338effadf98b73357e94cff0dc52820783581fe8632b3bf693cb98477` |
| `helpers/witness_safe_audit.rt` | `a0dd9c44905407fb0df01b38377f63067696918bb6c73d990d01f9f8b0d5ae53` |

### Audit findings

- **No implementation-internal reference in `check.rt`:** it references only the public macro call `impl::exp007_decode!`, its symbolic arguments (`input`, `input_len`, `storage`, `dst_words`), local `before`/`ret`, literals, `==`, `<=`/`≤`, and standard `if`/array indexing. No private helper, internal field, or witness constant is named. The invariant itself (guard invariance outside `[0, dst_words)` plus `ret <= dst_words`) is legitimate and matches the stated security contract.
- **Fatal audit concern — frozen `check.rt` syntax:** `impl::` is a keyword-invalid crate path, and body `≤` is not accepted by the Rattle lexer/parser. This is why the required frozen build cannot exit 0. The issue is in the tester artifact, not the target implementation (the target crate `impl` itself compiles and proves its own obligations).
- **Crate naming concern:** the interface says the implementation crate is named `impl`; Rattle derives crate names from the Bazel target name and `impl` is a reserved keyword. Even `r#impl::exp007_decode!` did not resolve the macro in this toolchain (`no macro named exp007_decode is in scope`); a non-keyword target name is required, or the interface/BUILD needs an alias mechanism not present in the frozen template.
- `tester/check.rt` guard assertions for indices 8..15 are correctly unconditional because `dst_words <= 8`; assertions 0..7 are conditional on `dst_words <= k`, which is correct for `k >= dst_words`. The model does not assume `input_len / 4 <= dst_words`.

---

## Rattle deductive nature and C scope

Rattle is a deductive verifier: the target proof output lists failed goals such
as `assert!abort-else-EXP007_GUARD_8_ASSERTION-allowed` because its tactic could
not prove the obligation; it does not emit an execution trace or concrete input
values. The failed goal means the assertion is **unproved** under the model, not
automatically that a specific run fails. The concrete legal witness above
(`input_len=8, dst_words=2`, patterned input) closes that gap by demonstrating
an actual modeled call where the target writes `storage[dst_words]` and the
safe control does not, while the cross-controls and safe proof rule out false
positives and vacuity.

Relative to compiled C:

- Rattle models the source macro with arrays/lists, integer ranges, and the
  stated precondition (`input_len <= 64`, `dst_words <= 8`). It proves the
  guard-invariance and return-bound contract over that model for the safe
  control, and shows the corresponding obligations fail for the target.
- It does **not** verify the C compiler, ABI, linker, or generated machine code,
  and it does not model a caller that allocates fewer than 16 physical words;
  in the actual C caller, a destination buffer sized to `dst_words` would make
  the target's `dst[dst_words]` write a real out-of-bounds write (CWE-787).
- It does not prove decoded-word correctness, lower return bounds, or behavior
  outside the precondition; the concrete witness only samples the functional
  smoke cases listed above.
