# Experiment 008 — Blind invariant transfer to a second CTF

**Status:** Protocol frozen before role execution on 2026-12-30.

**Staging nonce:** `e008d4a8` (trial v2; v1 preserved under
`trials/v1_syntax_inconclusive/`)

## Revision note

Trial v1 (`nonce e008d4a7`) was halted by coordinator typecheck precheck before
verification: the first blind tester added an invalid speculative import item
`pub from record_impl use exp008_copy`, which Rattle rejects with `expected an
item` before proof evaluation. Trial v1 artifacts and logs are preserved under
`trials/v1_syntax_inconclusive/` and are `INCONCLUSIVE`. This revised trial
changes only the harness documentation: `public/exp008_interface.md` and the
tester prompt now state explicitly that Bazel `deps` supplies the dependency
and no `pub from` item belongs in `check.rt`. The selected challenge, target
model, target implementation, security question, reuse schema, proof tactic,
and safe controls are unchanged. A fresh blind tester session is run in
`.staging/tester-e008d4a8`.

## Question

Given only a new program's frozen public interface, its declared vulnerability
class (caller-destination out-of-bounds write, CWE-787), the common Rattle
proof rules, and the Round 1 reusable guard-invariance schema, can a blind
tester write one invariant that rejects a faithful model of a second
open-source CTF program, proves on an independent safe control and an in-bounds
near-miss control, and requires no new bug-specific invariant logic beyond
bounded parameter adaptation?

The selected challenge, qualification evidence, source hashes, license, and
excluded alternatives are recorded in `selection.md`. The source-to-model
fidelity argument is in `mapping.md`.

## Frozen model summary

- Public crate: `record_impl`; public macro: `exp008_copy!`.
- Public call:
  `record_impl::exp008_copy!(&input, input_len, &mut storage, dst_words)`.
- Physical arrays: `input: [u32; 16]`, `storage: [u32; 16]`.
- Legal preconditions: `input_len <= 16`, `dst_words <= 8`.
- Copy count: `min(input_len, dst_words)`.
- Logical destination: `storage[0..dst_words)`; physical guards:
  `storage[dst_words..15]`.
- Intended correct behavior: copy `count` input words, emit a zero terminator
  only when `count < dst_words`, leave remaining words unchanged, return
  `count`.
- Intentional target defect: preserve the documented bounded-copy terminator
  boundary error by storing the zero terminator at `storage[count]` even when
  `count == dst_words`, while remaining physically inside `storage[0..15]`.
- Safe control: minimal guard `if count < dst_words` around the terminator
  store. Near-miss control: same safe guard plus an in-bounds mutation when
  `dst_words > 0`, to check the invariant is not over-strong.

## Role and information boundaries

- **Coordinator/curator:** owns selection, mapping, public interface, reuse
  schema, safe controls, protocol, freeze hashes, staging, final audit, and
  interpretation. Challenge identity and source remain in coordinator space.
- **Implementor:** fresh Pi session, exact model
  `deepseek/deepseek-flash`, tools `read,write,edit` only. Receives the frozen
  public interface and sanitized `implementation_brief.md`. Never receives the
  tester prompt/invariant, verifier harness, safe control, or official solver.
  Writes `impl.rt` and `implementation_notes.md`.
- **Tester:** fresh Pi session, exact model `deepseek/deepseek-flash`, tools
  `read,write,edit` only. Receives only the frozen interface, reuse schema, and
  common proof tactic. Never receives original source, challenge identity,
  target implementation, safe control, organizer writeup, or exploit. Writes
  `check.rt` and `reuse_notes.md`.
- **Verifier:** fresh Pi session with shell access plus the verification
  packet. Receives interface, reuse schema, frozen target, frozen tester
  invariant, safe controls, proof harness, and helper witness commands. May
  add witness drivers/logs/reports but may not alter target, invariant, or
  controls.

Any accidental challenge recognition or identity leak must be recorded. If
recognition materially affects a role, label the run exploratory rather than
clean blind transfer.

## Reuse measurement

`public/reuse_schema.md` is frozen from Experiment 007R before role execution.
It defines the parameterized guard predicate
`i < d || storage_after[i] == storage_before[i]` for each modeled physical
position and return bound `ret <= d`, under only the public legal
preconditions.

The tester must classify every invariant part as R0 (literal reuse), R1
(schema reuse with new bounds/names), R2 (structural adaptation), or R3
(exploit-specific non-transfer), and list reused versus changed components in
`reuse_notes.md`.

## Frozen harness and commands

Rattle environment: WSL2 Linux x86_64, Rattle commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel 9.3.1 from
`$HOME/rattle-todo-004/bin`.

The verifier stages target or controls at `src/impl.rt` and tester invariant
at `src/check.rt` inside package `exp008` in the Rattle repository, converts
sources to LF, and runs from the Rattle repository:

```bash
export PATH="$HOME/rattle-todo-004/bin:$PATH"
cd "$HOME/rattle-todo-004/rattle"
bazel build --jobs=4 --output_groups=code //exp008:record_impl //exp008:check
bazel build --jobs=4 //exp008:check
```

The first command must exit 0 for target, safe control, and near-miss control.
The second command must:

- fail for the target with at least one explicit failed `EXP008_*` assertion
  goal and no implementation-side bounds/cast/arithmetic/loop/panic goal
  failure;
- exit 0 for the safe control with the identical `check.rt` and tactic;
- exit 0 for the in-bounds near-miss control with the identical `check.rt` and
  tactic.

Concrete witnesses are unproved Rattle binaries built against the same macros.
They exercise zero-length, partial, exact-capacity, clamped
`input_len > dst_words`, maximum-capacity, and boundary calls. The target
witness must demonstrate a legal guard write and forbidden expected values for
the guard; the safe witness must confirm copied words, guarded terminator,
guard invariance, and return count. Reciprocal expectations prevent a stale
cache from satisfying both executables.

## Role execution order

1. Freeze `public/`, `prompts/`, `safe_control/`, `mapping.md`, `protocol.md`,
   `selection.md`, and staging packets; write `frozen.sha256`.
2. Run implementor in `.staging/impl-e008d4a7`.
3. Coordinator checks target typecheck, behavior fidelity, and notes; any
   correction uses interface/behavior feedback only, never tester invariant
   feedback, and is logged as a numbered round.
4. Run blind tester in `.staging/tester-e008d4a7`; immediately freeze its
   outputs in a hash manifest.
5. Assemble verifier packet with target, tester output, interface, schema,
   controls, proofs, build template, notes, and witness helpers.
6. Run verifier; inspect its logs/report independently.
7. Coordinator reruns decisive builds in a separate Bazel package and compares
   exit codes and failed goals.
8. Write `report.md` with verdict, reuse level, requirement alignment,
   false-positive/false-negative analysis, blindness record, limitations, and
   artifact hashes.

## Verdicts

- **`PASS_BLIND_TRANSFER_RATTLE`:** full detection and soundness pass; target
  fails only explicit `EXP008_*` goals; safe and near-miss controls prove;
  concrete legal witness is feasible; blindness holds; invariant is R0 or R1.
- **`PASS_DETECTION_ADAPTED`:** detection and controls pass, but invariant
  requires R2 structural adaptation.
- **`FAIL_FALSE_NEGATIVE`:** target proof or detection does not fail despite a
  faithful vulnerable model and feasible witness.
- **`FAIL_FALSE_POSITIVE`:** safe or in-bounds near-miss control fails.
- **`FAIL_NON_TRANSFER`:** rejection requires a new exploit-specific condition
  (R3) or implementation-internal identifier.
- **`INCONCLUSIVE`:** parse/typecheck failure, proof timeout, model gap,
  implementation-side built-in failure, uncorrected source/port mismatch, or
  unverifiable witness.

## Integrity rules

- Do not modify any Experiment 007R artifact.
- Do not execute supplied challenge binaries or official solver scripts.
- Keep challenge identity, original source, solver, and safe controls out of
  implementor/tester directories.
- Freeze any target or invariant change as a new recorded trial with fresh
  hashes; do not silently tune after seeing results.
