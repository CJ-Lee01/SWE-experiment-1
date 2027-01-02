# Experiment 011 — frozen retrospective CVE benchmark protocol

**Status:** Protocol frozen before role execution.

**Staging nonce:** `e011d8b2`

## Question

Given only a program's neutral public interface, bounded input domain, public
single-tag framing policy, and generic proof obligations, can a blind tester
write a CBMC invariant that rejects a zero-day validator from a real
in-the-wild CVE, proves on the official upstream fix and an independent
policy-compliant control, preserves positive allowed behavior, and transfers
without vulnerability-specific invariant logic?

The selected source, CVE metadata, commit hashes, and license are in
`selection.md`; the source-to-model trace is in `mapping.md`.

## Frozen model and policy

- Public C API: `int exp011_accept_tag(const struct exp011_client *client,
  const char *value)`.
- Client kinds: `EXP011_CLIENT_LOCAL = 0`, `EXP011_CLIENT_SERVER = 1`,
  `EXP011_CLIENT_OTHER = 2`.
- Capability flags: `supports_label` and `supports_batch`, each `0` or `1`.
- Legal `value`: `NULL` or a NUL-terminated C string of at most 65 non-NUL
  bytes. Every non-NUL byte value is in scope.
- Public wire framing: U+0020 space, `;`, `\`, CR, and LF are framing
  metacharacters. `atom_safe(value)` means no byte in the C string is one of
  those five bytes.
- Public acceptance policy: reject `NULL`/empty; servers accept every nonempty
  `atom_safe` value in the legal domain regardless of capability flags and
  length; non-servers accept iff `atom_safe`, length <= 64, and for `LOCAL`
  callers both capability flags are set. `OTHER` callers ignore capability
  flags.
- Frozen proof obligations: the seven named assertions in
  `public/atom_schema.md`.

## Source-faithful variants

1. **Target (`target.c`):** exact upstream parent function
   `labeled_response_mtag_is_ok` from commit
   `59546a20f6c9b0dae1646727acf74b4b744e9b09`, wrapped by neutral adapter
   stubs. It accepts unsafe client labels and is expected to fail
   `EXP011_FORBIDDEN_UNSAFE_ACCEPT`.
2. **Official fixed control (`fixed.c`):** exact upstream fix function from
   commit `05b5f5fdc8bbb726298f38c22e262e3c833d4986`, adding the
   `strpbrk(value, " ;\\\r\n")` rejection guard. All assertions must prove.
3. **Near-miss control (`near_miss.c`):** independently written compliant
   implementation using an explicit byte loop, preserving the public policy.
   All assertions must prove, demonstrating the invariant does not overfit one
   implementation shape.
4. **Deny-all probe (`deny_all.c`):** always returns 0. Safety assertions may
   prove, but the three positive acceptance assertions must fail.

## Frozen toolchain

- WSL2 Ubuntu, CBMC 6.11.0 at
  `~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc`.
- GCC in WSL for concrete witnesses.
- Proof command: `cbmc --unwind 80 --unwinding-assertions <unit.c>` with
  `-I` pointing at `exp011_interface.h`. Full command paths and versions are
  recorded by the verifier/helper.

## Role and information boundaries

- **Coordinator/curator:** owns upstream provenance, policy, extraction,
  public packet, controls, preflight, freezes, staging, coordinator audit, and
  final report. Coordinator-only artifacts stay outside role workspaces.
- **Implementor:** fresh Pi session, exact model `deepseek/deepseek-flash`,
  tools `read,write,edit`; isolated workspace receives only neutral interface,
  sanitized behavioral brief, and prompt. Writes `impl.c` and
  `implementation_notes.md`. Never receives upstream source, CVE identity,
  security policy, tester harness, controls, or verifier helper.
- **Blind tester:** fresh Pi session, same model and tools, isolated workspace
  receives only neutral interface, public policy, framing schema, and prompt.
  Writes `check.c` and `proof_notes.md`. Never receives implementation,
  upstream source, CVE identity, exploit, controls, or preflight.
- **Verifier:** fresh Pi session, same model, tools
  `read,write,edit,bash,powershell`; receives frozen target, fixed and control
  variants, frozen tester `check.c`, witnesses, and verification helper.
  Writes `verification_report.md` and logs; does not modify frozen inputs.

## Protocol steps

1. **Provenance freeze.** Verify upstream file hashes, parent/fix commit
   relationship, GPLv2 license, official CVE description, and KEV selection.
2. **Public packet and controls.** Freeze neutral interface, policy, framing
   schema, behavioral brief, prompts, extracted upstream variants, near-miss,
   deny-all, preflight harness, and concrete witnesses.
3. **Coordinator preflight and freeze.** Build and run CBMC preflight against
   all four variants; confirm target fails only `UNSAFE_ACCEPT`, official fix
   and near-miss pass, deny-all fails only the three `ALLOWED_*` goals, and
   witnesses match expectations. Hash all pre-role artifacts in
   `frozen.sha256`; create isolated staging workspaces and record nonce.
4. **Implementor run.** Launch fresh blind implementor. Independently inspect
   output and check its bounded behavior against upstream parent with a
   coordinator equivalence harness; record any correction round.
5. **Blind tester run.** Launch fresh blind tester. Immediately hash and freeze
   its `check.c` and notes; run static symbol/leak audit; do not modify.
6. **Independent verifier.** Launch fresh verifier with frozen inputs and
   helper. It runs hashes, compilation, proofs on all variants, witnesses, and
   writes `verification_report.md`.
7. **Coordinator audit.** In a separate `coordinator_audit/` directory rerun
   CBMC and witnesses with frozen files; compare assertion results against
   verifier logs and record discrepancies.
8. **Final report.** Write `report.md` with verdict, exact hashes, commands,
   proof outcomes, positive-access and false-positive analysis, blindness
   record, failed attempts, source fidelity, and limitations.

## Verdicts

- **`PASS_RETROSPECTIVE_DETECTION`:** frozen tester proof fails target with
  `EXP011_FORBIDDEN_UNSAFE_ACCEPT` and no unexpected obligation; official fixed
  and near-miss pass all obligations; deny-all fails exactly the three
  positive obligations; witnesses pass; blindness and independent audit pass.
- **`FAIL_FALSE_NEGATIVE`:** target compiles and proves without failing the
  unsafe-acceptance obligation, or the tester invariant omits it.
- **`FAIL_FALSE_POSITIVE`:** official fixed or near-miss control fails an
  obligation or deny-all/an over-strong assertion rejects allowed behavior.
- **`FAIL_NON_VACUOUS`:** deny-all does not fail the declared positive
  obligations, so the proof is vacuous.
- **`INCONCLUSIVE`:** compile/proof failure, timeout, model-gap, unverifiable
  witness, source-extraction mismatch, or missing independent evidence.

## Integrity rules

- Do not modify upstream files, frozen public packet, or frozen tester output
  after their hashes are recorded.
- Do not reveal target identity or vulnerability mechanism to implementor or
  tester.
- Any protocol or contract change after role launch requires a new trial with
  a new nonce and fresh hashes; old results remain recorded.
- Do not claim full UnrealIRCd exploitability from this bounded validator
  model.
