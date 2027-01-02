# Experiment 011 — retrospective source-faithful CVE detection plan

## Outcome

Determine whether a blind proof-driven-development tester, given only a neutral
C interface, bounded input domain, public protocol policy, and a generic
single-tag framing schema, can write a CBMC proof harness that:

1. rejects the exact upstream vulnerable function from **CVE-2026-114713**;
2. accepts the exact official upstream fix and a policy-compliant near-miss
   control;
3. preserves positive acceptance behavior by rejecting a deny-all probe; and
4. exhibits concrete legal witnesses of both the violating and allowed cases.

This is a retrospective benchmark on real exploited code, not a reconstruction
of a synthetic bug. The scored vulnerable target embeds the exact
`labeled_response_mtag_is_ok` function extracted from pinned upstream parent
commit `59546a20f6c9b0dae1646727acf74b4b744e9b09`; the safe reference embeds the
same function from official fix commit
`05b5f5fdc8bbb726298f38c22e262e3c833d4986`.

## Planner gate

**Gate passed: the request and prior experiment context resolve all
consequential user-owned decisions.** The user asked to test whether
proof-driven development could catch recent in-the-wild vulnerabilities. We
selected an active KEV target (`CVE-2026-114713`, KEV 2026-11-13, CWE-140) with
a pinned single-function fix and a feasible local verifier. Technical choices
(bounded C adapter, CBMC 6.11.0, 65-byte legal string bound) affect evidence
strength rather than the user-owned goal and are stated as explicit limits in
`protocol.md` and `mapping.md`.

## Contracts and behavioral boundaries

- **Public API:** `int exp011_accept_tag(const struct exp011_client *client,
  const char *value)`, frozen in `public/exp011_interface.h` and
  `public/exp011_interface.md`.
- **Legal input domain:** client kind in `{LOCAL, SERVER, OTHER}`; capability
  flags in `{0,1}`; `value` either `NULL` or a NUL-terminated string of at
  most 65 non-NUL bytes. The string byte alphabet is unconstrained except for
  the C NUL terminator.
- **Policy:** every accepted value must be a single unescaped-safe wire atom;
  empty values and unsafe local users are rejected; server clients are exempt
  from capability and length limits; non-servers have a 64-byte bound.
- **Proof schema:** the seven explicit CBMC assertions `EXP011_FORBIDDEN_*`
  and `EXP011_ALLOWED_*` frozen in `public/atom_schema.md`.
- **Source fidelity:** target and fixed function bodies are extracted
  byte-for-byte from the pinned upstream files; only neutral types/macros and a
  thin wrapper are added. The implementor's blind reconstruction is separately
  checked for bounded behavioral equivalence to the upstream parent.

## Acceptance evidence

- **Detection:** frozen tester `check.c` compiles and CBMC fails the vulnerable
  target with `EXP011_FORBIDDEN_UNSAFE_ACCEPT` (and no unexpected failure).
- **Soundness:** identical `check.c` passes on the official fixed variant and
  on the independent policy-compliant near-miss control with zero failed
  assertions.
- **Non-vacuity:** identical `check.c` passes the safety obligations on the
  deny-all probe but fails `EXP011_ALLOWED_LOCAL`, `EXP011_ALLOWED_OTHER`, and
  `EXP011_ALLOWED_SERVER`.
- **Concrete feasibility and witnesses:** unproved C witnesses compile and run
  for all four variants, showing legal unsafe acceptance on the parent and
  correct behavior on fixes/controls.
- **Blindness:** implementor and tester packets contain no CVE identity,
  UnrealIRCd name, CWE, exploit text, upstream source, official patch, or
  control files. No role reports recognition.
- **Independent verification:** fresh verifier session and separate
  coordinator audit reproduce the same results.

## Roles and handoff

- **Coordinator/curator:** owns selection, policy, schema, extraction, controls,
  freezes, staging, coordinator audit, and final report.
- **Implementor:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit`; receives only the neutral interface and sanitized
  behavioral brief; writes `impl.c` and `implementation_notes.md`.
- **Blind tester:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit`; receives only neutral interface, public policy, framing
  schema, and harness instructions; writes `check.c` and `proof_notes.md`.
- **Verifier:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit,bash,powershell`; receives frozen target, controls, tester
  harness, and helper; independently runs all checks and writes
  `verification_report.md`.

## Non-goals and limits

- No live UnrealIRCd server, IRC parser, linked-server transport, or
  server-to-server command execution is executed.
- The experiment proves bounded validator conformance, not full exploitability
  or absence of unrelated bugs.
- The 65-byte bound is a finite-model limit; it exercises the 64/65 boundary
  and all shorter C strings, but not unbounded symbolic lengths.
- CBMC assertion failure is an unproved obligation over all bounded inputs;
  concrete witnesses establish feasibility but do not replace the universal
  proof on fixed/control variants.
