# Experiment 012 — retrospective source-faithful CVE detection plan

## Outcome

Determine whether a blind proof-driven-development tester, given only a neutral
C interface, bounded input domain, public ownership policy, and generic
four-obligation schema, can write a CBMC proof harness that:

1. rejects the exact upstream vulnerable rewrite function from
   **CVE-2026-53266**;
2. accepts the exact official upstream fix and an independent policy-compliant
   near-miss control;
3. preserves positive continue and rewrite behavior by rejecting a deny-all
   probe; and
4. exhibits concrete legal witnesses across shared/private backing and
   eligible/ineligible cases.

This is the second source-faithful retrospective target in the benchmark. The
scored vulnerable target embeds the exact `ebt_snat_tg` function extracted from
Linux parent commit `3027ecbdb5fdf9200251c21d4818e4c447ef78e1`; the fixed
control embeds the same function from official fix commit
`67ba971ae02514d85818fe0c32549ab4bfa3bf49`.

## Planner gate

**Gate passed.** The user asked whether proof-driven development could have
caught recent in-the-wild vulnerabilities. Experiment 011 established a
validator-level retrospective detection result on CVE-2026-114713. Experiment
012 supplies a second, structurally different memory-ownership target so the
benchmark is not based on one CVE or one bug shape. Technical choices (bounded
14-byte prefix model, CBMC 6.11.0, explicit shared backing) are stated limits.

## Contracts and behavioral boundaries

- **Public API:** `int exp012_rewrite(struct exp012_packet *packet)`, frozen in
  `public/exp012_interface.h` and `public/exp012_interface.md`.
- **Legal input domain:** `packet` is non-NULL; `prefix[14]` and `mac[6]` are
  arbitrary bytes; `backing`, `payload_kind`, and `arp_mode` take their two
  defined enum values; for `EXP012_BACKING_SHARED`, `shared[i] == prefix[i]`
  for all 14 bytes on entry; for private backing `shared` is arbitrary and
  unobserved.
- **Policy:** eligible rewrite is `payload_kind == ARP &&
  arp_mode == REWRITE && prefix[4] == 6`; eligible calls must place `mac` at
  `prefix[8..13]`, leave bytes `0..7` unchanged, never mutate shared backing,
  and return 1. Ineligible calls must leave prefix and shared backing unchanged
  and return 1.
- **Proof schema:** four explicit CBMC assertions frozen in
  `public/atom_schema.md`.
- **Source fidelity:** target and fixed function bodies are extracted
  byte-for-byte from pinned upstream files. Neutral types and memory-model
  shims are added around them. An independent blind implementation is checked
  for bounded behavioral equivalence to the vulnerable upstream behavior.

## Acceptance evidence

- **Detection:** frozen tester `check.c` compiles and CBMC fails the vulnerable
  target with `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` only.
- **Soundness:** identical `check.c` proves all four obligations on the official
  fixed variant and independent near-miss control.
- **Non-vacuity:** identical `check.c` passes both safety obligations on
  `deny_all.c` and fails exactly `EXP012_ALLOWED_CONTINUE` and
  `EXP012_ALLOWED_ARP_REWRITE`.
- **Concrete feasibility:** GCC witnesses compile and run for all variants and
  show the violating shared-backing mutation on target and safe behavior on
  fixed/near-miss.
- **Blindness:** implementor and tester packets contain no CVE identity,
  kernel/product name, CWE, upstream symbol, patch, exploit detail, controls,
  or verifier artifacts.
- **Independent verification:** a fresh verifier session and separate
  coordinator audit reproduce every failed-obligation set and witness output.

## Roles and handoff

- **Coordinator/curator:** owns selection, policy, schema, extraction, controls,
  freezes, staging, coordinator audit, and final report.
- **Implementor:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit`; receives only the neutral interface, domain, and sanitized
  behavioral brief; writes `impl.c` and `implementation_notes.md`.
- **Blind tester:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit`; receives only neutral interface, domain, ownership policy,
  and obligation schema; writes `check.c` and `proof_notes.md`.
- **Verifier:** fresh Pi `deepseek/deepseek-flash` session with
  `read,write,edit,bash,powershell`; receives frozen variants, harness,
  controls, and helper; independently executes all checks and writes
  `verification_report.md`.

## Non-goals and limits

- No Linux kernel build, network namespace, bridge, ebtables rule, ARP socket,
  splice-imported page, or live exploit is executed.
- The model covers a bounded 14-byte logical prefix and ownership state, not
  full skb fragment topology, allocation failure, or page-cache mechanics.
- An assertion failure is an unproved universal obligation over the bounded
  domain; concrete witnesses show feasibility, not proof replacement.
- This second target improves cross-CVE evidence but does not estimate a
  general false-negative rate.
