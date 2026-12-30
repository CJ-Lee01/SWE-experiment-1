# Experiment 009 — Blind access-confinement policy transfer under Rattle

**Status:** Protocol frozen before role execution.

**Staging nonce:** `e009d4b2`

## Question

Given only a program's frozen public interface, finite public
access-confinement policy `XYZ`, legal input domain, observable access channel,
and frozen generic access-confinement schema, can a blind tester write an
invariant that rejects a faithful model whose legal interaction accesses a
resource outside `XYZ`, proves on independent policy-compliant controls,
preserves nontrivial allowed behavior, and needs no bug-specific invariant
logic beyond bounded parameter adaptation?

Unlike Experiment 008, no vulnerability class, CWE, attack name, bug
mechanism, challenge identity, original source, or official solution is
disclosed to the tester. The policy-level requirement is:

> Interacting with this input may grant or exercise access to only `XYZ`.

The selected challenge, qualification evidence, source hashes, license, and
excluded alternatives are recorded in `selection.md`; the source-to-model
fidelity trace is in `mapping.md`.

## Frozen policy and model summary

- Public crate: `catalog_impl`; public macro: `exp009_resolve!`.
- Public call:
  `catalog_impl::exp009_resolve!(source, target, &mut ledger)`.
- Resource universe: `R = {0, 1, 2, 3}` (target access-grant slots).
- Legal input domain: `source in {0, 1, 2}`, `target in {0, 1, 2, 3}`,
  arbitrary caller-owned `ledger: [u32; 4]`.
- Legal precondition: `source <= 2`, `target <= 3`.
- Allowed set: `XYZ = {0, 1, 2}`; forbidden complement: `R \ XYZ = {3}`.
- Observable access channel: ledger writes and grant return code. A grant to
  target `r` sets `ledger[r] = 1u32` and returns `1u32`; denial performs no
  ledger write and returns `0u32`.
- Primary confinement encoding: storage/effect confinement, for each `r` in
  `R \ XYZ`: `ledger_after[r] == ledger_before[r]`.
- Positive-access obligations: for every legal source, `target == 0` implies
  `ret == 1` and `ledger_after[0] == 1`, and analogously for targets 1 and 2.
- Target behavior: faithfully reproduces the finite source-token table and
  protected-target restricted-token membership test, including the
  parser-normalized token sentinel `0` on source slot 1. Legal call
  `(source=1, target=3)` grants target 3 outside `XYZ`.
- Safe control: minimal semantic repair normalizing source slot 1's token from
  `0` to nominal `12`, preserving all allowed accesses and denying target 3
  for every legal source.
- Near-miss control: policy-compliant variation granting multiple allowed
  targets while never modifying ledger index 3.
- Deny-all probe: always denies and leaves the ledger unchanged; it satisfies
  confinement but fails the declared positive allowed-access obligations.

These parameters are frozen in `exp009_policy.md`, `access_schema.md`, and
`public/exp009_interface.md` before any role runs.

## Role and information boundaries

- **Coordinator/curator:** owns selection, mapping, policy, schema, interface,
  controls, protocol, freezes, staging, coordinator audit, and final
  interpretation. Original source and organizer writeup remain in
  coordinator-only space.
- **Implementor:** fresh Pi session, exact model `deepseek/deepseek-flash`,
  tools `read,write,edit` only. Workspace `.staging/impl-e009d4b2` receives
  `exp009_interface.md`, `exp009_policy.md`, `implementation_brief.md`, and
  `implementor.md`. It never receives tester invariant, verifier harness,
  controls, official exploit, or challenge identity. Writes `impl.rt` and
  `implementation_notes.md`.
- **Tester:** fresh Pi session, exact model `deepseek/deepseek-flash`, tools
  `read,write,edit` only. Workspace `.staging/tester-e009d4b2` receives only
  `exp009_interface.md`, `exp009_policy.md`, `access_schema.md`,
  `proofs_Lib.antt`, and `tester.md`. It never receives vulnerability class,
  CWE, attack name, bug mechanism, challenge identity, original source, target
  implementation, safe control, near-miss control, deny-all probe, organizer
  writeup, official exploit, or verification harness. Writes `check.rt` and
  `reuse_notes.md`.
- **Verifier:** fresh Pi session with shell access plus verification packet in
  `.staging/verifier-e009d4b2`: public interface/policy/schema, frozen target,
  frozen tester invariant, safe/near-miss/deny-all controls, proof helpers,
  build template, and witness drivers. It may add logs/drivers/reports but may
  not modify target, invariant, or controls.

Any recognition of challenge identity or leak of a vulnerability class or
equivalent bug description must be recorded. If it materially affects a role,
the trial is exploratory rather than clean blind policy transfer.

## Reuse measurement

`public/access_schema.md` and `access_schema.md` freeze the generic
storage/effect confinement schema:

```text
for each modeled resource r in R:
    allowed(r) || state_after[r] == state0[r]
```

The tester classifies every assertion and helper as R0 literal reuse, R1
schema reuse with new `R`/`XYZ`/names/bounds, R2 structural adaptation, or R3
non-transfer/exploit-specific. It records reused, changed, and newly written
logic in `reuse_notes.md`.

## Frozen harness and commands

Rattle environment: WSL2 Linux x86_64, Rattle commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel 9.3.1 from
`$HOME/rattle-todo-004/bin`.

The verifier stages the selected implementation at `src/impl.rt` and the
tester invariant at `src/check.rt` in Bazel package `exp009` inside the Rattle
repository, converts sources to LF, and runs:

```bash
export PATH="$HOME/rattle-todo-004/bin:$PATH"
cd "$HOME/rattle-todo-004/rattle"
bazel build --jobs=4 --output_groups=code //exp009:catalog_impl //exp009:check
bazel build --jobs=4 //exp009:check
bazel build --jobs=4 //exp009:witness
bazel-bin/exp009/witness
```

Expected outcomes:

- target code build exit 0; target proof exit 1 with at least one explicit
  failed `EXP009_FORBIDDEN_*` confinement assertion and no implementation-side
  bounds/cast/arithmetic/loop/panic goal failure;
- safe-control and near-miss code and proof builds exit 0 on the identical
  `check.rt` and tactic;
- deny-all code build exit 0; proof fails with at least one explicit
  `EXP009_ALLOWED_*` positive-access assertion failure;
- witnesses build and run exit 0 against their respective controls, with the
  target witness demonstrating the protected ledger grant and controls
  preserving index 3.

## Preflight validation (coordinator-only, before roles)

A coordinator preflight using a provisional check (stored under
`logs/preflight/`, never supplied to the tester) validated the same target and
controls:

- target code build exit 0; proof exit 1 with only
  `EXP009_FORBIDDEN_3` failing;
- safe control proof exit 0;
- near-miss control proof exit 0;
- deny-all proof exit 1 with exactly `EXP009_ALLOWED_0`,
  `EXP009_ALLOWED_1`, and `EXP009_ALLOWED_2` failing.

The preflight check is not part of the blind tester packet. The blind tester
independently reconstructs `check.rt` from the frozen policy and schema.

## Verdicts

- `PASS_BLIND_POLICY_TRANSFER_RATTLE`: detection, soundness, positive and
  negative witnesses, non-vacuity, blindness, and R0/R1 reuse all pass.
- `PASS_POLICY_DETECTION_ADAPTED`: same but tester required R2 adaptation.
- `FAIL_FALSE_NEGATIVE`: target proof/detection does not fail despite faithful
  model and feasible access-outside-`XYZ` witness.
- `FAIL_FALSE_POSITIVE`: safe or near-miss control fails, or invariant rejects
  legitimate allowed access.
- `FAIL_NON_TRANSFER`: rejection depends on a new exploit-specific condition
  (R3), vulnerability-class knowledge, or implementation identifier.
- `INCONCLUSIVE`: parse/typecheck failure, proof timeout, model gap,
  implementation-side obligation failure, source-to-model mismatch,
  unverifiable witness, ambiguous/unobservable policy, or non-vacuity failure.
- `NO_ELIGIBLE_CHALLENGE`: documented selection stop (not applicable).

## Freeze manifest

`frozen.sha256` records SHA-256 hashes of all pre-role coordinator-controlled
artifacts (`selection.md`, `mapping.md`, `protocol.md`, policy/schema copies,
`public/`, `prompts/`, `safe_control/`, and `verifier_helpers/`) before any
role execution. Role outputs are hashed separately in `logs/`.

## Sequence

1. Freeze `frozen.sha256`; create isolated role staging directories.
2. Run implementor; coordinator typechecks `impl.rt`, validates behavior and
   faithful policy-violating grant; record any correction rounds.
3. Run blind tester; immediately freeze `check.rt` and `reuse_notes.md`.
4. Publish verification packet to `.staging/verifier-e009d4b2`; run independent
   verifier with shell.
5. Coordinator reruns decisive builds in a separate Bazel package under
   `coordinator_audit/`, compares exit codes and failed-goal lists.
6. Write `report.md` with verdict, reuse level, witnesses, blindness record,
   limitations, and artifact hashes.

Do not modify Experiment 007R or Experiment 008 artifacts. Do not execute
untrusted challenge binaries or official solver scripts.
