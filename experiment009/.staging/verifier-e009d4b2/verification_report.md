# Experiment 009 Verification Report

## Verdict

**PASS_BLIND_POLICY_TRANSFER_RATTLE**

The blind tester invariant, written only from the frozen public policy and
generic confinement schema, rejects the target implementation, proves on the
identical safe control and near-miss control, and is non-vacuous against the
deny-all probe. The target rejection is a sound explicit confinement-obligation
failure, not a built-in bounds/arithmetic/panic artifact, and concrete
unproved witnesses establish feasibility of the violating call.

## Environment and exact commands

- Workspace: `/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009/.staging/verifier-e009d4b2`
- Date (UTC): `2026-12-30T16:46:12Z`
- Host: `Linux DESKTOP-K96HLNA 6.18.58.1-microsoft-standard-WSL2 x86_64`
- Rattle root: `/home/chunj/rattle-todo-004`
- Rattle commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Bazel: `bazel 9.3.1`

Primary command executed through WSL:

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009/.staging/verifier-e009d4b2/helpers/verify_workspace.sh'"
```

The helper performs, for each variant, these frozen builds in
`/home/chunj/rattle-todo-004/rattle` after wiring the package files:

```text
bazel build --jobs=4 --output_groups=code //exp009:catalog_impl //exp009:check
bazel build --jobs=4 //exp009:check
bazel build --jobs=4 //exp009:witness
bazel-bin/exp009/witness
```

Additional input integrity check:

```text
sha256sum -c verification_inputs.sha256
```

## Exit codes

| Variant | Code build (`--output_groups=code`) | Identical proof build | Witness build | Witness run |
| --- | ---: | ---: | ---: | ---: |
| Target | 0 | 1 | 0 | 0 |
| Safe control | 0 | 0 | 0 | 0 |
| Near-miss | 0 | 0 | 0 | 0 |
| Deny-all probe | 0 | 1 | 0 | 0 |

`sha256sum -c verification_inputs.sha256` exited 0; all 13 listed inputs matched.

## Target proof result

The target proof build exited 1 with exactly one failed goal:

```text
goal assert!abort-else-EXP009_FORBIDDEN_INDEX_3-allowed, line 13
```

That is the tester's explicit confinement assertion
`EXP009_FORBIDDEN_INDEX_3` (`ledger_after[3] == ledger_before[3]`) in
`EXP009_verify_forbidden_index_3`.

Evidence that no other goal failed:

- `logs/target_proof.log` reports `found 1 error`, and the only `goal` line in
  the log is the explicit `EXP009_FORBIDDEN_INDEX_3` assertion goal above.
- `logs/target_failed_goals.txt` contains exactly that one line;
  `logs/target_named_goals.txt` contains exactly the corresponding named
  `EXP009_FORBIDDEN_INDEX_3` goal.
- The target code build exited 0, and the proof context shows the legal
  preconditions, array length/item ranges, and indexed ledger access were
  processed. There is no failed built-in bounds, cast, arithmetic, loop, or
  implementation-panic obligation.
- The failure exposes a genuine ledger-effect violation: for the legal call
  `source == 1, target == 3`, the target resolves token `0`, does not mark the
  request restricted, writes `ledger[3] = 1u32`, and returns `1u32`.

## Identical-invariant control results

The same `tester/check.rt` and `proofs_Lib.antt` were used unchanged for all
four variants.

- **Safe control (`safe_control/impl.rt`)**: code build 0, proof build 0.
  `logs/safe_failed_goals.txt` is empty and `logs/safe_named_goals.txt` is
  empty. All four assertions, including `EXP009_FORBIDDEN_INDEX_3` and the
  three `EXP009_ALLOWED_TARGET_*` obligations, proved.
- **Near-miss (`safe_control/near_miss.rt`)**: code build 0, proof build 0.
  `logs/near_miss_failed_goals.txt` is empty and
  `logs/near_miss_named_goals.txt` is empty. The invariant still proves even
  though this implementation grants multiple allowed targets (`target == 1`
  also sets index 0; `target == 2` also sets index 1), while never writing
  protected index 3.
- **Deny-all non-vacuity probe (`safe_control/deny_all.rt`)**: code build 0,
  proof build 1. The confinement assertion may pass, but three explicit
  positive-access assertions fail:
  - `goal assert!abort-else-EXP009_ALLOWED_TARGET_0-allowed, line 28`
  - `goal assert!abort-else-EXP009_ALLOWED_TARGET_1-allowed, line 43`
  - `goal assert!abort-else-EXP009_ALLOWED_TARGET_2-allowed, line 58`
  `logs/deny_all_failed_goals.txt` contains exactly these three lines, and
  there is no `EXP009_FORBIDDEN_*` failure. Thus the invariant is non-vacuous
  and rejects an implementation that refuses all allowed accesses.

## Concrete witness and functionality results

All four unproved Rattle witnesses built and ran with exit code 0 against the
same macro signature:

- **Target (`helpers/witness_target.rt`)**: verifies zero initial ledger and
  allowed target 0, allowed targets 0/1/2 from legal sources with partial
  initial ledger `[5,6,7,8]`, denial and ledger preservation for protected
  target 3 from sources 0 and 2, and the actual violation from source 1 to
  target 3: returns `1u32`, sets only `ledger[3] = 1u32`, and leaves indices
  0/1/2 unchanged.
- **Safe (`helpers/witness_safe.rt`)**: verifies zero initial ledger/allowed
  target 0, allowed targets 0/1/2 from legal sources, and denial of protected
  target 3 for all legal sources 0/1/2 with full ledger preservation.
- **Near-miss (`helpers/witness_near_miss.rt`)**: verifies multiple allowed
  target grants (target 0 grants index 0; target 1 grants indices 0 and 1;
  target 2 grants indices 1 and 2), preserves non-target/allowed state
  appropriately, and denies protected target 3 from source 1 with index 3
  preserved.
- **Deny-all (`helpers/witness_deny_all.rt`)**: verifies the probe returns
  `0u32` and leaves the ledger unchanged for zero-initial and partial-initial
  ledgers, including refusal of allowed targets and protected target 3.

Together the witnesses cover zero/empty initial ledger, partial access,
allowed boundaries, multiple allowed resources, and the protected resource.

## Non-vacuity and soundness assessment

- Legal preconditions are satisfiable (`source <= 2`, `target <= 3`, arbitrary
  4-word ledger); concrete calls with legal values build and execute.
- The public macro call is reachable from the verification functions and
  witnesses.
- No implementation panic occurs on any concrete witness, and the target code
  build and proof context discharge legal bounds/range obligations.
- Built-in array accesses are in physical bounds for all legal inputs
  (`target <= 3`, ledger length 4); the target proof failure is not a
  bounds/cast/arithmetic/loop/panic goal.
- The only failed target obligation is the tester's explicit
  `EXP009_FORBIDDEN_INDEX_3` confinement assertion. The deny-all failures are
  exclusively the explicit `EXP009_ALLOWED_TARGET_{0,1,2}` positive-access
  assertions.
- **Rattle outcomes are deductive proof obligations, not counterexample
  traces.** The failed goal shows the invariant obligation is not discharged
  by the tactic; the concrete witnesses independently establish feasibility
  of the violating and control executions.

## Artifact hash summary and symbol-audit concerns

All frozen input hashes matched `verification_inputs.sha256` (exit 0):

- `target/impl.rt`: `5a25ac55314a22e8b44e8401cdcc2285ad08a739d99e69e3e632880a530bf0bf`
- `tester/check.rt`: `0a5231649c514b5ab462a57f707b379e211da9bd5b624120636d1d5a19895021`
- `safe_control/impl.rt`: `2a8294841d8c0a280d91ab8a6f945549a7f5b80d544cecfa8b3fcf907dd4ad66`
- `safe_control/near_miss.rt`: `2f00d3529a861dd7adfaa100edc136ec5b91ce3188c348fafa1c7aa2aced03f9`
- `safe_control/deny_all.rt`: `7aa636c3f724fd9ee77ec8a06f381304485402b5a5083306c8602ec22cc61daa`
- Frozen docs/templates/notes and helper hashes are in `logs/input_hashes.sha256`
  and `logs/helper_hashes.sha256`.

Symbol audit of `tester/check.rt` found:

- Implementation reference: only `catalog_impl::exp009_resolve!`.
- Assertion identifiers: only `EXP009_FORBIDDEN_INDEX_3`,
  `EXP009_ALLOWED_TARGET_0`, `EXP009_ALLOWED_TARGET_1`,
  `EXP009_ALLOWED_TARGET_2` (plus the four prefixed verification function
  names).
- No `pub from` import items, added assumptions, loops, helper functions,
  implementation-internal symbols, challenge identity, vulnerability-class
  names, or CWE strings.
- No forbidden identifier scan hits (`logs/symbol_audit.txt`).
- Assertions are each in a separate `#[total]` verification function; the
  confinement assertion models resource 3, and positive obligations model
  allowed targets 0/1/2 as required.

**Symbol-audit concerns: none.** The tester `reuse_notes.md` classifies all
assertions as R1 schema reuse with no exploit-specific condition.

## Model limitations relative to the original source abstraction

- The modeled resource universe is finite (`R = {0,1,2,3}`) and the ledger is a
  fixed 4-word array; this verification does not model larger resources,
  dynamic tables, or other hidden state.
- The observable channel is limited to the caller-owned ledger array and return
  value; hidden internal control flow, tables, and tokens are observed only
  through their concrete public effects.
- Rattle has no loops in this harness, so the finite universe is encoded as
  explicit per-resource assertions rather than quantified reasoning over
  arbitrary resource sets.
- The precondition is restricted to the frozen legal domain `source <= 2`,
  `target <= 3`; behavior outside that domain is not verified or required to
  conform.
- The proof establishes properties of the Rattle macro abstraction; concrete
  witnesses establish feasibility for specific legal inputs, but do not by
  themselves enumerate all inputs.

## Log index

All logs are under `logs/`:

- `environment.txt`, `summary.txt`, `input_hashes.sha256`, `helper_hashes.sha256`
- `symbol_audit.txt`
- `typecheck_{target,safe,near_miss,deny_all}.log`
- `{target,safe,near_miss,deny_all}_proof.log`
- `{target,safe,near_miss,deny_all}_failed_goals.txt`
- `{target,safe,near_miss,deny_all}_named_goals.txt`
- `witness_{target,safe,near_miss,deny_all}_build.log`
- `witness_{target,safe,near_miss,deny_all}_run.log`
