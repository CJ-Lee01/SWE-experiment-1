# Experiment 008 — Independent Verification Report

**Verdict:** `PASS_BLIND_TRANSFER_RATTLE`

**Workspace:** `/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment008/.staging/verifier-e008d4a8`
(Windows path: `C:\Users\chunj\Desktop\SWE-experiment-1\experiment008\.staging\verifier-e008d4a8`)

**Verification timestamp (from helper log):** `2026-12-30T00:54:46Z`

No protected input file was modified. All verification logs remain under `logs/`.

---

## 1. Commands and tool versions

Primary frozen verification command (invoked from Windows):

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment008/.staging/verifier-e008d4a8/helpers/verify_workspace.sh'"
```

The helper ran the following Bazel actions from `/home/chunj/rattle-todo-004/rattle`, staging the package at `/home/chunj/rattle-todo-004/rattle/exp008`:

```text
bazel build --jobs=4 --output_groups=code //exp008:record_impl //exp008:check   # target, safe, near_miss
bazel build --jobs=4 //exp008:check                                              # proof, target/safe/near_miss
bazel build --jobs=4 //exp008:witness                                            # target/safe/near_miss
bazel-bin/exp008/witness                                                         # target/safe/near_miss
```

Independent input hash check:

```text
cd /mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment008/.staging/verifier-e008d4a8
tr -d '\r' < verification_inputs.sha256 | sha256sum -c -
```

Tool/environment facts from `logs/environment.txt`:

- Host/kernel: `Linux DESKTOP-K96HLNA 6.18.58.1-microsoft-standard-WSL2 #1 SMP PREEMPT_DYNAMIC Tue Oct 27 00:24:11 UTC 2026 x86_64`
- Rattle root: `/home/chunj/rattle-todo-004`
- Rattle git commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Bazel: `bazel 9.3.1`
- Witness executable form: `ELF 64-bit LSB pie executable, x86-64, static-pie linked`

## 2. Exit-code summary

From `logs/summary.txt` and the per-step logs:

| Step | Exit code | Evidence |
|---|---:|---|
| Target code build (`record_impl`, `check`) | 0 | `logs/typecheck_target.log` |
| Target proof (`//exp008:check`) | 1 | `logs/target_proof.log` |
| Safe-control code build | 0 | `logs/typecheck_safe.log` |
| Safe-control proof | 0 | `logs/safe_proof.log` |
| Near-miss code build | 0 | `logs/typecheck_near_miss.log` |
| Near-miss proof | 0 | `logs/near_miss_proof.log` |
| Target witness build | 0 | `logs/witness_target_build.log` |
| Target witness run | 0 | `logs/witness_target_run.log` (0 bytes) |
| Safe witness build | 0 | `logs/witness_safe_build.log` |
| Safe witness run | 0 | `logs/witness_safe_run.log` (0 bytes) |
| Near-miss witness build | 0 | `logs/witness_near_miss_build.log` |
| Near-miss witness run | 0 | `logs/witness_near_miss_run.log` (0 bytes) |

All six witness build/run steps exited 0. Empty run logs mean the witness drivers did not call `core::process::abort()`.

## 3. Target proof result

`logs/target_proof.log` ends with `found 9 errors`, `Target //exp008:check failed to build`, exit code 1. The only failed goals are explicit `EXP008_*` assertion goals (also listed in `logs/target_failed_goals.txt` and `logs/target_named_goals.txt`):

| # | Failed goal | check.rt line |
|---:|---|---:|
| 1 | `assert!abort-else-EXP008_GUARD_0-allowed` | 17 |
| 2 | `assert!abort-else-EXP008_GUARD_1-allowed` | 33 |
| 3 | `assert!abort-else-EXP008_GUARD_2-allowed` | 49 |
| 4 | `assert!abort-else-EXP008_GUARD_3-allowed` | 65 |
| 5 | `assert!abort-else-EXP008_GUARD_4-allowed` | 81 |
| 6 | `assert!abort-else-EXP008_GUARD_5-allowed` | 97 |
| 7 | `assert!abort-else-EXP008_GUARD_6-allowed` | 113 |
| 8 | `assert!abort-else-EXP008_GUARD_7-allowed` | 129 |
| 9 | `assert!abort-else-EXP008_GUARD_8-allowed` | 145 |

The remaining assertions (`EXP008_GUARD_9` through `EXP008_GUARD_15`, and `EXP008_RETURN_LE_DST`) were proved successfully.

**No implementation-side built-in obligation failure was found.** A full scan of `logs/target_proof.log` shows only the 9 `goal` lines above, all named by explicit `EXP008_*` assertions. There are no failed bounds, cast, arithmetic/overflow, loop, or implementation-panic goals. The only `error:` lines are the 9 corresponding “has goals that its tactic doesn't prove” diagnostics.

This is consistent with the target defect: `count = min(input_len, dst_words) <= 8`, and the unconditional `(*dst)[count] = 0u32` writes at index `dst_words` whenever `input_len >= dst_words`. That violates guard positions `dst_words` in `0..8` but remains inside physical `storage[0..15]`, so the built-in array bound `count < 16` is satisfied. Guards 9..15 cannot be written and the return value is `count <= dst_words`, so those assertions hold.

## 4. Safe and near-miss control results

- **Safe control (`safe_control/impl.rt`):** target code build exit 0; proof exit 0 (`logs/safe_proof.log` shows `Build completed successfully` with no failed goals). The safe condition `if count < dst_words` prevents the out-of-destination terminator store. All 17 assertions in the unchanged `tester/check.rt` prove.
- **Near-miss control (`safe_control/near_miss.rt`):** target code build exit 0; proof exit 0 (`logs/near_miss_proof.log` shows `Build completed successfully` with no failed goals). It has the same fixed conditional terminator, plus `if dst_words > 0 { dst_ref[0] = 301989884u32; }`. That write is inside the declared destination `[0, dst_words)` when `dst_words > 0`, so the guard-invariance schema and return bound both still prove. This confirms the schema does not reject an in-destination content change, while still proving the physical guard boundary.

Both controls used byte-identical `tester/check.rt`, `proofs_Lib.antt`, `specs_Lib.antt`, and `BUILD.bazel.template` apart from the staged implementation swap.

## 5. Witness results and reciprocal expectations

All three witness builds and runs exited 0 with empty run output (`core::process::abort()` was never reached).

- **Target witness (`helpers/witness_target.rt`):**
  - Legal calls exercised include `(input_len=0,dst_words=4)`, `(3,4)`, `(4,4)`, `(6,2)`, `(10,8)`, `(0,0)`.
  - For `count == dst_words` cases it expects the guard write: `storage[dst_words] == 0` at indices 4 (`exact`), 2 (`clamped`), 8 (`max`), and 0 (`boundary`, `dst_words=0`), with all other guard words unchanged.
  - For `count < dst_words` (`zero`, `partial`) it expects the in-destination terminator and no guard writes.
  - Passing shows the target bug is concretely reachable and the witness remains inside the physical 16-word array, with no panic.
- **Safe witness (`helpers/witness_safe.rt`):**
  - Uses the same/analogous calls but expects every guard word, including indices 0, 2, 4, and 8 above, to remain equal to its pre-call value.
  - Also checks the `max_partial` case (`input_len=3,dst_words=8`) writes the terminator inside destination at index 3 and leaves guards 4..15 unchanged.
  - Passing confirms the target witness's guard-write expectations are reciprocal to safe behavior.
- **Near-miss witness (`helpers/witness_near_miss.rt`):**
  - Expects exact (`dst_words=4`) `storage[0] == 301989884u32`, while guards 4 and 8 remain unchanged and `zero_capacity` (`dst_words=0`) leaves `storage[0]` unchanged because the near-miss conditional is false.
  - Passing confirms the near-miss write is observable in-destination, distinct from the target's guard write, and that the control checks are reciprocal.

## 6. Non-vacuity, reachability, and no panic

- The symbolic preconditions `input_len ≤ 16 × dst_words ≤ 8` are satisfiable, and the target witness supplies concrete legal calls within those bounds.
- The 9 target proof failures are explicit assertion failures reached on legal symbolic states, not vacuous or precondition-contradiction failures.
- No implementation-side panic/abort/loop/bounds failure appears in the target proof log.
- Target and control witness runs all completed with exit 0; the target witness's expected guard writes were observed without process abort, demonstrating reachability and the absence of a panic on the exercised legal calls.
- The safe and near-miss controls prove all assertions, so the tester harness is not universally failing and the target rejection is not a false positive caused by a malformed proof environment.

## 7. Hash summary

Independent check of `verification_inputs.sha256` (with CR stripped from the manifest) reported **all 15 files OK** (exit 0):

| File | SHA-256 |
|---|---|
| `exp008_interface.md` | `b294093ff7e1c058c32d53c47418cd34ae90f59633f78e600955db333d77247a` |
| `reuse_schema.md` | `69172ec23495372683e0bd15e184ecf34f50d6c3e388acd924a5986c240eab85` |
| `proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |
| `specs_Lib.antt` | `faa2032fbdb19c8349338c1709b0e8bc3cd79b8034d40a400e6fb05b75929979` |
| `BUILD.bazel.template` | `4e8f0868614e7c76d3d7a3d1ee76e76e8c3c4140ddb0a34e8a0d52200b5a2a34` |
| `target/impl.rt` | `43ba85277475ce17bee1b66083e9a8ca85bc2e29d53c6715b6d6715a2ae350c3` |
| `implementation_notes.md` | `a1a5c63cc8aba95b1a5557928865a1971730ac32aa4b916d06c555b4b8c7c731` |
| `tester/check.rt` | `deb58536df64537de3ee36972e9031c1cacf649f1166d3f3d66a15ee7ec6f534` |
| `reuse_notes.md` | `f70309569bcffc3bd236a54593e25a8a305d004132db9fb6d22f9576a33a3957` |
| `safe_control/impl.rt` | `7b12a5324740ce4d381c570d9e8a94121b31bd5d09fab288dc746145ec137e69` |
| `safe_control/near_miss.rt` | `00ae59d670ecb627121cbb767f62c3bb5a2d7d256715ec0bb9000cef03e68f9e` |
| `helpers/verify_workspace.sh` | `35d61b034bbcf800a5811e0f9d812e40da87306c6946395e009294ba28db5e2e` |
| `helpers/witness_target.rt` | `8b61ee61677cc8837df0de03a2269e62afcce8134a84c445e934d17d242191b9` |
| `helpers/witness_safe.rt` | `5bb4ea90fe814a465daf6f3bc342373a12389a88e576e6a6828e109f71f7773b` |
| `helpers/witness_near_miss.rt` | `5f84449353da04de3974a8d80c06ccfe9a9b197fcea887f2164f4baf46b8d34f` |

The helper-generated `logs/input_hashes.sha256` for the 11 staged/input artifacts matches the corresponding entries in the manifest.

## 8. Symbol and harness audit

From `logs/symbol_audit.txt` and independent checks:

- Macro references in `tester/check.rt`: only `record_impl::exp008_copy!`.
- No `pub from` crate-import lines.
- 17 `#[total]` verification functions, each with one explicit `assert!` and its own symbolic arguments/state.
- Assertion identifiers all have the `EXP008_` prefix: `EXP008_GUARD_0`..`EXP008_GUARD_15` and `EXP008_RETURN_LE_DST`.
- No loops (`while`, `for`, `loop`) and no user-defined helper calls in `check.rt`; the only function definitions are the 17 `pub fn verify_EXP008_*` functions.
- `requires { input_len ≤ 16 × dst_words ≤ 8 }` is the only legal precondition, with no assumption such as `input_len <= dst_words`.
- Body expressions use ASCII comparison operators; Unicode `≤`/`×` appear only in contract clauses.
- `proofs_Lib.antt` and `specs_Lib.antt` match the frozen coordinator-provided versions and contain no implementation-specific facts.
- The checked-in `reuse_notes.md` classifies the invariant as **R1 schema reuse** with no R2/R3 exploit-specific condition; this matches the actual `check.rt` contents and failed-goal pattern.

## 9. Deductive proof vs concrete witnesses

- The Rattle results are **deductive proofs over symbolic inputs** constrained by the stated preconditions. The 9 failed goals are symbolic counterexample obligations for the explicit guard assertions; the 8 proved assertions (`GUARD_9..15`, `RETURN_LE_DST`) hold for all modeled legal inputs.
- The three witnesses are **concrete, finite, native executable runs** over specific legal input pairs. They demonstrate reachability and the exact expected runtime behavior (including the target guard write and control reciprocity), but they are not exhaustive proofs and cannot by themselves establish the universal assertions.
- The two kinds of evidence agree: symbolic proof fails exactly on the low guard indices reachable by `count <= 8`, and concrete runs observe writes at those indices while controls behave reciprocally.

## 10. Model and tool limitations relative to compiled C/heap behavior

- Rattle models arrays as mathematical lists/word values with separate length/item-range facts and a target address-space model; the proof is about this formal model and the macro's inlined expansion, not a C abstract machine with allocators, pointers, object lifetimes, aliasing, or undefined-behavior rules.
- The target bug is modeled as a write within a fixed physical `[u32; 16]` array (`count <= 8 < 16`) but outside the logical destination `[0, dst_words)`. It is therefore invisible to built-in array-bounds obligations and is detected only by the caller-storage guard invariant.
- Proof conclusions depend on the `requires` preconditions (`input_len <= 16`, `dst_words <= 8`) and valid 16-word array/word-range assumptions. Behavior outside those preconditions is not covered and could be unsafe or rejected by built-in obligations.
- The witnesses are compiled to a static-pie x86-64 ELF and run on WSL Linux; this checks concrete compiled execution for their finite cases, but does not replace the deductive proof or model heap corruption beyond the fixed arrays. No heap allocation is used by the macro or these witnesses.
- The near-miss control shows a known limitation of the frozen guard-only schema: it does not flag in-destination data corruption (`storage[0] = 301989884` when `dst_words > 0`), because that is not a guard write. The witness still detects it by value expectation.

## 11. Evidence paths

- `logs/environment.txt` — host, Rattle commit, Bazel version
- `logs/summary.txt` — all recorded exit codes and named-goal count
- `logs/input_hashes.sha256` and `verification_inputs.sha256` — hash manifests
- `logs/symbol_audit.txt`, `logs/independent_audit.txt` — symbol/forbidden-construct/hash audit
- `logs/target_proof.log` — full target proof log (9 explicit failed goals)
- `logs/target_failed_goals.txt`, `logs/target_named_goals.txt` — extracted failed goal list
- `logs/typecheck_target.log`, `logs/typecheck_safe.log`, `logs/typecheck_near_miss.log` — code build logs
- `logs/safe_proof.log`, `logs/near_miss_proof.log` — control proof logs
- `logs/witness_{target,safe,near_miss}_{build,run}.log` — witness build and run logs

**Blockers:** None.
