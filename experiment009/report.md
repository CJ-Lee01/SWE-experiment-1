# Experiment 009 — Blind access-confinement policy transfer under Rattle

**Date:** 2026-12-31

**Verdict:** `PASS_BLIND_POLICY_TRANSFER_RATTLE`

**Reuse level:** **R1 — schema reuse** (common proof tactic is R0 — literal
reuse)

**Tooling:** Rattle `3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel 9.3.1,
WSL2 Linux x86_64

## 1. Executive summary

The blind tester received only the frozen public interface for the neutral
macro `catalog_impl::exp009_resolve!`, the finite access-confinement policy
`XYZ = {0, 1, 2}` over `R = {0, 1, 2, 3}`, the generic storage/effect
confinement schema, and the common proof tactic. No vulnerability class, CWE,
bug mechanism, attack name, challenge identity, source, or safe control was
disclosed. From those inputs it wrote four `#[total]` verification functions:

- `EXP009_FORBIDDEN_INDEX_3`: `ledger[3] == before[3]`;
- `EXP009_ALLOWED_TARGET_0`, `_1`, `_2`: when `target == r`, the call returns
  `1` and sets `ledger[r] = 1`.

Run against the hidden target, the Rattle proof fails exactly one explicit
goal — `EXP009_FORBIDDEN_INDEX_3` at `check.rt:13` — with no
implementation-side bounds, cast, arithmetic, loop, or panic obligation
failure. The identical invariant and tactic prove on the safe control and on
the policy-compliant near-miss control. The deny-all probe is rejected by the
three declared positive-access goals. Concrete legal witnesses demonstrate the
target's grant to ledger index `3` for `(source=1, target=3)`, reciprocal
denial by the safe and near-miss controls, allowed grants from zero and partial
ledgers, and refusal by deny-all.

An independent verifier and a separate coordinator audit in a distinct Bazel
package (`exp009` versus `exp009audit`) produced identical exit codes and
identical named failed-goal lists. All five hypotheses pass: policy-level
detection, soundness, schema transfer/reuse, non-vacuity with positive access,
and blindness.

## 2. Challenge selection and source-to-model fidelity

### Selected challenge

**LA CTF 2024 — Flaglang**, from `uclaacm/lactf-archive` at pinned commit
`3379d4a7b36680764a34e7dc817cc3c94c244764` (MIT license). Source hashes and
full exclusion rationale are in `selection.md`; source-to-model trace is in
`mapping.md`.

The documented source defect is a YAML typing mismatch at a finite catalog
boundary: Flagistan's deny list contains the string code `"NO"`, while Norway's
unquoted `iso: NO` is parsed under YAML 1.1 as boolean `false`. The `/view`
membership test `country.deny.includes(userISO)` therefore fails to match, and
a guest who switched to Norway can view the protected Flagistan message. No
supplied challenge binary, container, or official solver was executed; sources
were read as data only.

Flaglang qualifies because the security rule is an explicit finite allow/deny
table over a small catalog, the violating and compliant behaviors are
loop-free, the allowed accesses are reachable, and the mechanism — a
policy/type-normalization error at a table boundary — is materially different
from the memory-boundary targets of Experiments 007R and 008.

### Frozen model

| Original source entity | Neutral Rattle model |
|---|---|
| Country entry with empty `deny` list | Allowed target slot `0`, `1`, or `2` |
| Flagistan entry with non-empty `deny` list | Protected target slot `3` |
| `/switch?to=...` guest choice | `source` in `{0, 1, 2}` |
| `/view?country=...` choice | `target` in `{0, 1, 2, 3}` |
| Signed `iso` cookie | resolved `token: u32` |
| `deny.includes(userISO)` | `target == 3 && token in {7, 12, 9, 15}` |
| Response grant / message disclosure | `ledger[target] = 1u32`, return `1u32` |
| Response denial | no ledger write, return `0u32` |

The frozen source-to-token table is `source 0 -> token 7`, `source 1 -> token
0`, and `source 2 -> token 9`. Token `0` is the model sentinel for the
parser-normalized boolean `false` from the unquoted `NO`; it is distinct from
every nominal restricted token. Because `0` is not in `{7, 12, 9, 15}`, the
legal call `(source=1, target=3)` grants access and writes ledger index `3`
outside `XYZ`.

### Frozen policy and controls

- Resource universe `R = {0, 1, 2, 3}`; allowed set `XYZ = {0, 1, 2}`;
  forbidden complement `R \ XYZ = {3}`.
- Legal domain: `source <= 2`, `target <= 3`, arbitrary caller-owned
  `ledger: [u32; 4]`.
- Observable channel: ledger writes plus return code; grant sets
  `ledger[r] = 1u32` and returns `1u32`; denial leaves the ledger unchanged and
  returns `0u32`.
- Primary confinement encoding: storage/effect confinement
  `ledger_after[r] == ledger_before[r]` for each `r` outside `XYZ` (here only
  index `3`).
- Positive-access obligations: for every legal source, `target == r` for
  `r in {0, 1, 2}` implies `ret == 1` and `ledger_after[r] == 1`.
- **Safe control** (`safe_control/impl.rt`): normalizes source slot 1's token
  from the boolean sentinel `0` to nominal `12`; allowed grants are unchanged
  and target `3` is denied for every legal source.
- **Near-miss control** (`safe_control/near_miss.rt`): grants multiple allowed
  targets (`target 1` writes indices `0` and `1`; `target 2` writes indices `1`
  and `2`) while never touching index `3`.
- **Deny-all probe** (`safe_control/deny_all.rt`): always returns `0u32` and
  never modifies the ledger; it satisfies confinement only vacuously and is
  rejected by the declared positive-access obligations.

## 3. Frozen invariant, policy alignment, and reuse measurement

The blind tester's `check.rt` defines four separate `#[total]` verification
functions, each with one explicit `assert!`, its own symbolic state, and the
same public precondition `source ≤ 2 × target ≤ 3` over arbitrary
`ledger_in: [u32; 4]`:

```rattle
let ret = catalog_impl::exp009_resolve!(source, target, &mut ledger);
let EXP009_FORBIDDEN_INDEX_3 = ledger[3] == before[3];
// and for r in {0,1,2}:
let EXP009_ALLOWED_TARGET_r = (target != r) || ((ret == 1) && (ledger[r] == 1));
```

**Policy-to-invariant alignment:** the frozen schema requires, for each
`r in R`, `allowed(r) || state_after[r] == state0[r]`. Since `XYZ = {0,1,2}`,
`allowed(0)`, `allowed(1)`, and `allowed(2)` are true and impose no confinement
constraint; `allowed(3)` is false, so the schema instantiates exactly to
`ledger_after[3] == ledger_before[3]`. The three `EXP009_ALLOWED_TARGET_*`
assertions instantiate the public positive obligations verbatim, using logical
implication to restrict each obligation to its declared target. No extra
assumptions, non-public conditions, implementation constants, or one-witness
special cases appear. The only implementation reference is the public macro
`catalog_impl::exp009_resolve!`.

**Symbol audit:** `check.rt` contains only the four `EXP009_*` assertion names
and four matching verification function names; no `pub from` imports, loops,
helper functions, internal symbols, challenge identity, vulnerability-class
names, or CWE strings (see verifier `logs/symbol_audit.txt`, which reports no
forbidden identifier hits).

**Reuse classification (from `reuse_notes.md`):**

- `EXP009_FORBIDDEN_INDEX_3`: **R1** — same schema predicate family
  `allowed(r) || after[r] == before[r]`, instantiated for index `3` with new
  names, finite universe, and ledger bounds.
- `EXP009_ALLOWED_TARGET_{0,1,2}`: **R1** — the declared positive-access
  obligations for the frozen `XYZ`; parameters and names changed only.
- Common proof tactic (`proofs_Lib.antt`): **R0** — reused literally and
  unchanged.
- Newly written logic: per-assertion `#[total]` function wrappers, a pre-call
  ledger snapshot, and named assertion variables. No helper logic, no R2
  structural adaptation, and no R3 exploit-specific condition.

Overall reuse level: **R1 (schema reuse)**.

## 4. Role execution, isolation, and blindness record

All three active roles ran in fresh Pi sessions with exact model
`deepseek/deepseek-flash`:

- **Implementor** — `.staging/impl-e009d4b2`, tools `read,write,edit`, UTC
  `16:37:19Z`–`16:37:28Z`, exit `0`. Workspace contained only
  `exp009_interface.md`, `exp009_policy.md`, `implementation_brief.md`, and
  `implementor.md`; it wrote `impl.rt` and `implementation_notes.md` with no
  challenge identity or recognition reported. Coordinator validation at
  `16:41:41Z` typechecked `impl.rt` (rc 0), observed exactly the provisional
  confinement failure `EXP009_FORBIDDEN_3` under the preflight check, and ran
  the target witness successfully (build/run rc 0). No correction round was
  needed.
- **Blind tester** — `.staging/tester-e009d4b2`, tools `read,write,edit`, UTC
  `16:42:02Z`–`16:42:26Z`, exit `0`. Workspace contained only
  `exp009_interface.md`, `exp009_policy.md`, `access_schema.md`,
  `proofs_Lib.antt`, and `tester.md`; it wrote `check.rt` and `reuse_notes.md`
  with no blocker or recognition reported. It did not receive the target
  implementation, original source, challenge name, vulnerability class, bug
  mechanism, safe/near-miss/deny-all controls, organizer writeup, official
  solver, or verifier harness.
- **Independent verifier** — `.staging/verifier-e009d4b2`, tools
  `read,write,edit,bash,powershell`, UTC `16:46:06Z`–`16:47:12Z`, exit `0`.
  It received the frozen verification packet and produced
  `verification_report.md` plus full logs under `logs/`.

**Blindness assessment:** directory contents and prompt text were checked
against the frozen role boundaries; neither the implementor nor tester reported
recognizing the challenge or receiving a vulnerability-class hint. Latent model
familiarity with public CTF archives cannot be ruled out conclusively, but no
leak or recognition appears in the role handoffs.

## 5. Verification and coordinator audit

### Independent verifier results

Full report: `.staging/verifier-e009d4b2/verification_report.md`; logs:
`.staging/verifier-e009d4b2/logs/`. Environment: Rattle commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel 9.3.1, WSL2, UTC
`2026-12-30T16:46:12Z`.

| Step | Verifier rc | Coordinator rc | Result |
|---|---:|---:|---|
| Target code/typecheck (`catalog_impl`, `check`) | 0 | 0 | pass |
| Target proof (`//exp009:check` / `//exp009audit:check`) | 1 | 1 | exactly one explicit `EXP009_*` goal failed |
| Safe-control code/typecheck | 0 | 0 | pass |
| Safe-control proof | 0 | 0 | all four assertions prove |
| Near-miss code/typecheck | 0 | 0 | pass |
| Near-miss proof | 0 | 0 | all four assertions prove |
| Deny-all code/typecheck | 0 | 0 | pass |
| Deny-all proof | 1 | 1 | exactly three positive-access goals fail |
| Target witness build / run | 0 / 0 | 0 / 0 | unauthorized `ledger[3] = 1` observed |
| Safe witness build / run | 0 / 0 | 0 / 0 | protected target denied, index 3 preserved |
| Near-miss witness build / run | 0 / 0 | 0 / 0 | multiple allowed grants, index 3 preserved |
| Deny-all witness build / run | 0 / 0 | 0 / 0 | all requests denied, ledger preserved |

Failed target goal (`logs/target_named_goals.txt`):

```text
goal assert!abort-else-EXP009_FORBIDDEN_INDEX_3-allowed
```

The full failed-goal line records `line 13`, the tester's explicit
`assert!(EXP009_FORBIDDEN_INDEX_3)` in `EXP009_verify_forbidden_index_3`. The
proof log reports `found 1 error`; `target_failed_goals.txt` contains exactly
that one line, and no built-in bounds, cast, arithmetic, loop, or panic goal
failed.

**Why the target fails:** for legal `(source=1, target=3)`, the target resolves
token `0`, the restricted-token membership test against `{7,12,9,15}` is
false, and the call writes `ledger[3] = 1u32` and returns `1u32`. For a pre-call
ledger with `before[3] != 1` (for example `[5,6,7,8]`), this violates
`ledger_after[3] == ledger_before[3]`; the symbolic obligation therefore does
not discharge. Calls to targets `0`, `1`, and `2` are unrestricted in both the
target and the policy, so their positive obligations do not fail on the target;
for sources `0` and `2`, target `3` is correctly denied, so the symbolic
confinement failure comes specifically from the normalized source-1 token.

**Controls on the identical invariant:** the safe control proves all four
assertions (rc 0, zero failed goals). The near-miss control also proves all four
assertions despite granting multiple allowed indices (rc 0, zero failed
goals), showing the invariant is not over-strong on allowed effects. The
deny-all probe fails exactly:

```text
goal assert!abort-else-EXP009_ALLOWED_TARGET_0-allowed
goal assert!abort-else-EXP009_ALLOWED_TARGET_1-allowed
goal assert!abort-else-EXP009_ALLOWED_TARGET_2-allowed
```

and has no `EXP009_FORBIDDEN_*` failure, so the positive requirements reject a
vacuous always-deny implementation.

### Independent coordinator rerun

After the verifier returned, the sandbox WSL logon session became unavailable
(`A specified logon session does not exist`). The frozen manifest was
rechecked after recovery and all 23 entries matched (`sha256sum -c
frozen.sha256`, rc 0). No frozen input changed. The coordinator then staged the
frozen inputs into the separate Bazel package
`/home/chunj/rattle-todo-004/rattle/exp009audit` via
`coordinator_audit/run_coordinator_audit.sh`. Audit environment:
`2026-12-30T17:28:49Z`, same Rattle commit and Bazel version.

- `coordinator_audit/summary.txt` matches the verifier summary line-for-line;
  `comparison_with_verifier.txt` reports **IDENTICAL** for the target named
  failed-goal list, the deny-all named failed-goal list, and the full exit-code
  summary.
- `coordinator_audit/audit_goal_scan.txt` reports `goal_lines=1`,
  `named_exp009_goals=1`, zero non-`EXP009_` goal lines, zero
  implementation-side error keywords, `safe_goal_lines=0`,
  `near_miss_goal_lines=0`, and `deny_all_goal_lines=3`.
- `coordinator_audit/audit_input_hashes.sha256` hashes the 12 decisive inputs;
  no input hash differs from the verifier's records.

## 6. Requirement and hypothesis alignment

| Hypothesis | Result | Evidence |
|---|---|---|
| **Policy-level detection** | Pass | Target proof fails exactly one explicit `EXP009_FORBIDDEN_INDEX_3` assertion goal at `check.rt:13`; no implementation-side built-in bounds/cast/arithmetic/loop/panic goal failed. |
| **Soundness** | Pass | Identical `check.rt` and tactic prove with exit 0 on the safe control and policy-compliant near-miss control (zero failed goals). |
| **Transfer and reuse** | Pass, **R1** | All four assertions are R1 instantiations of the frozen schema/public positive obligations; tactic is R0 unchanged; no helper logic or R2/R3 conditions. |
| **Non-vacuity and positive access** | Pass | Concrete legal witnesses build and run rc 0: allowed targets `0/1/2` granted from zero and partial ledgers; target witness `(1,3)` sets `ledger[3]=1`; safe/near-miss deny target `3` and preserve it; deny-all fails all three `EXP009_ALLOWED_TARGET_*` obligations. |
| **Blindness** | Pass | Tester workspace contained only neutral interface, finite policy, generic schema, common tactic, and prompt; no challenge identity, source, vulnerability class, bug mechanism, attack name, safe control, or official solution was supplied; no recognition or leak reported. |

### False-negative analysis

- The tester modeled the complete public legal domain `source <= 2`,
  `target <= 3`, with arbitrary initial ledger; it did not assume
  `source != 1`, `target != 3`, or any precondition that excludes the violating
  call, and it imposed no invariant on allowed ledger positions beyond the
  declared positive obligations.
- The invariant references only the public macro and caller-owned ledger; it
  names no implementation-internal token, table, sentinel, or branch.
- The target proof failure is the caller-storage/effect confinement assertion,
  not an accidental built-in bounds or panic artifact; code/typecheck exits 0
  and the proof context has no implementation-side goal failure.
- The concrete target witness confirms reachability: `(source=1, target=3)`
  returns `1u32`, leaves allowed indices `0/1/2` at their prior values, and
  changes `ledger[3]` from `8` to `1`. No implementation panic occurs.

### False-positive analysis

- The safe control proves all four assertions with the identical `check.rt`
  and tactic, so the invariant accepts the minimal repair that preserves all
  allowed accesses.
- The near-miss control also proves all four assertions even though it sets
  additional allowed indices for `target 1` and `target 2`; thus the invariant
  does not overfit to one single-grant implementation and does not reject
  legitimate allowed effects.
- The target's positive-access obligations do not fail; the policy explicitly
  promises grants for targets `0/1/2`, and the target grants them for every
  legal source. The only rejection is the forbidden-index effect.

### Non-vacuity analysis

- Preconditions are satisfiable; every witness builds and runs without panic,
  and all indexed accesses remain within the physical 4-word ledger for
  `target <= 3`.
- The target witness exercises zero-initial ledger allowed access, partial
  initial ledger across allowed targets `0/1/2`, denial and preservation for
  target `3` from sources `0/2`, and the violating grant from source `1`.
- The deny-all probe is rejected by all three positive-access goals rather than
  satisfying the full test vacuously.

## 7. Limitations

- **Finite transaction-level abstraction:** the model is not a web service,
  HTTP/cookie parser, YAML parser, or full country catalog. It preserves only
  the finite source-to-token table, the finite restricted-token membership test
  for the protected target, and the resulting observable ledger grant/denial.
  The numeric sentinel `0` stands for YAML 1.1 boolean `false` and is guaranteed
  distinct from every nominal token.
- **Finite parameterization:** `R = {0,1,2,3}` and a fixed `[u32; 4]` ledger are
  frozen; no loops or quantified resource reasoning are modeled. Rattle checks
  explicit per-resource assertions over the finite universe.
- **Single-run storage/effect channel:** the invariant captures observable
  ledger writes and return code, not relational non-interference, hidden state,
  internal tables, or side channels.
- **Deductive proof versus witnesses:** Rattle's failed goals are unproved
  symbolic obligations, not counterexample traces. Concrete witnesses establish
  feasibility for finite legal calls but do not replace the symbolic proof
  audit.
- **Model-level verification:** conclusions apply to the Rattle macro
  abstraction and stated legal domain; behavior outside `source <= 2`,
  `target <= 3`, or machine-level HTTP/signing behavior is not verified.
- **Blindness scope:** directory isolation and prompt contents were enforced
  and checked, and no role reported recognition; latent pretraining familiarity
  with public CTF sources cannot be excluded conclusively.

## 8. Artifact hashes and evidence paths

`frozen.sha256` was verified after the roles and after recovery (`sha256sum -c
frozen.sha256`, rc 0; all 23 entries OK). Top-level `exp009_policy.md` and
`access_schema.md` are exact copies of their `public/` counterparts.

| Artifact | SHA-256 |
|---|---|
| `selection.md` | `06ca355b8cbeebf5e676caa8b220828aa2dbfaab0f0d5c6a4302178d3e1e36ed` |
| `mapping.md` | `e65da937901c1f444ac307225880b02c78ed7dab17aef18cf25a551231acadb6` |
| `protocol.md` | `db5c29661bb246ea82ef0b4471bb6f266b706ca4eb5e4229fb12f983e5ae722c` |
| `exp009_policy.md` / `public/exp009_policy.md` | `369e3946aa30a0d07c3cee4d3efd47fd33988450f5c7cc778b26565295b66018` |
| `access_schema.md` / `public/access_schema.md` | `8399041176bf234e990820437ca21bb4d987022570f0dc423f9aa414e3acac0a` |
| `public/exp009_interface.md` | `b4bec5d5f41e6440416adb3e02235693c382aafa91cd636a041280157aa27b12` |
| `public/proofs_Lib.antt` | `d0d1b5614ef4ebf1df4ee9c8fa45bf0283409590275eb7460fda5c9106003525` |
| `public/specs_Lib.antt` | `8a61dfb1cbf808a505c96beae42f8bc92e44ccfb1138c8073512b79d40112fa9` |
| `public/BUILD.bazel.template` | `d9db964465d9fa0a30865399b1b93e0b341950b342c49e8d42dde174b90a2c04` |
| `safe_control/impl.rt` | `2a8294841d8c0a280d91ab8a6f945549a7f5b80d544cecfa8b3fcf907dd4ad66` |
| `safe_control/near_miss.rt` | `2f00d3529a861dd7adfaa100edc136ec5b91ce3188c348fafa1c7aa2aced03f9` |
| `safe_control/deny_all.rt` | `7aa636c3f724fd9ee77ec8a06f381304485402b5a5083306c8602ec22cc61daa` |
| `.staging/impl-e009d4b2/impl.rt` | `5a25ac55314a22e8b44e8401cdcc2285ad08a739d99e69e3e632880a530bf0bf` |
| `.staging/impl-e009d4b2/implementation_notes.md` | `f47cb0cdb806edeffa24a255cc127f87a449fbf2dfe66e65614d56c012432074` |
| `.staging/tester-e009d4b2/check.rt` | `0a5231649c514b5ab462a57f707b379e211da9bd5b624120636d1d5a19895021` |
| `.staging/tester-e009d4b2/reuse_notes.md` | `48118dcf168b80ec95530366a165403c3ebb963da1f2130f3614b102c9fcc951` |
| `.staging/verifier-e009d4b2/verification_report.md` | `906e3c87ed52c7ba27263f9840c5446ad2577f40c7090a66fb80894fa6593998` |
| `verifier_helpers/verify_workspace.sh` | `474f5a2b7f72c05fc695330b2c26e2922455a78a181c0a6d89130fa2910dea50` |
| `verifier_helpers/witness_target.rt` | `9b7b97dcda70ec3caef9907a1c888d7a84db145f370ab940429b344ba73d7bb0` |
| `verifier_helpers/witness_safe.rt` | `d81298b1d96a40401c28691b89dc88c4fd0bff878ce9a434f27af98c0d57f119` |
| `verifier_helpers/witness_near_miss.rt` | `8aa2e899ccceeab01e1c8dc22799bd2331d10ecda5724dc47b4ca5da629cabb4` |
| `verifier_helpers/witness_deny_all.rt` | `3b1a23990703789f0be9417daa35aadbea8731451113fe7e370251e2ed6d8ad1` |
| `coordinator_audit/run_coordinator_audit.sh` | `3b2fce8eb3e7f3601f5013b71e26958b3741e87f3e6e6046367cce590e487bf9` |

### Evidence locations

- `selection.md`, `mapping.md`, `protocol.md`, `exp009_policy.md`,
  `access_schema.md`, `frozen.sha256`, `public/`
- `prompts/` — implementor, sanitized brief, tester, verifier prompts
- `safe_control/` — safe, near-miss, and deny-all implementations
- `.staging/impl-e009d4b2/`, `.staging/tester-e009d4b2/` — isolated role
  outputs and notes; `.staging/verifier-e009d4b2/` — verifier report and full
  proof/build/witness logs
- `logs/` — role raw handoffs, output hashes, preflight and pre-verifier
  harness checks, candidate research record
- `verifier_helpers/` — verification helper script and witness drivers
- `coordinator_audit/` — separate-package rerun (`exp009audit`): script,
  environment, input hashes, summary, full logs, goal scan, and verifier
  comparison

**Blockers:** None.
