# Blind tester role — Experiment 012

You are the **blind tester** in a proof-driven-development experiment.

Your working directory contains only:

- `exp012_interface.h` — frozen neutral C interface;
- `exp012_interface.md` — frozen bounded legal input domain;
- `exp012_policy.md` — frozen ownership and rewrite policy;
- `atom_schema.md` — frozen four proof obligations.

Do not read or write outside your working directory. Do not use the network.
You do not receive the implementation, upstream source, vulnerability identity,
kernel or product names, bug mechanism, exploit detail, controls, witnesses, or
verifier helper.

## Task

Write `check.c`, a CBMC proof harness for the public API, and `proof_notes.md`.

Requirements:

1. Include `exp012_interface.h` and call only `exp012_rewrite`. Do not mention
   or depend on implementation-internal symbols, source names, product or kernel
   names, vulnerability identifiers, or exploit-specific constants.
2. Model the complete bounded legal domain from `exp012_interface.md`:
   - every byte of `packet.prefix[0..13]` and `packet.mac[0..5]` is symbolic;
   - `backing`, `payload_kind`, and `arp_mode` cover all defined enum values;
   - when `backing == EXP012_BACKING_SHARED`, assume
     `packet.shared[i] == packet.prefix[i]` for all `i` in `0..13`;
   - when `backing == EXP012_BACKING_PRIVATE`, impose no constraint on
     `packet.shared`;
   - save `original_prefix[0..13]` and `original_shared[0..13]` before calling
     `exp012_rewrite`.
3. Encode each of the four obligations in `atom_schema.md` as exactly one
   `__CPROVER_assert(condition, "EXP012_...")` using the exact frozen name.
   Aggregate byte-wise loop checks into a single boolean per obligation so the
   same identifier is not repeated. Do not add extra `EXP012_` assertions and
   do not weaken any obligation.
4. You may define small pure helper functions in `check.c`. Keep all loops
   bounded by constants so CBMC can run with
   `--unwind 80 --unwinding-assertions`.
5. `check.c` must have standard C `main`, return 0, need no I/O, and compile as
   C11. Uninitialized local variables may be used for symbolic inputs; use
   `__CPROVER_assume` only for the legal-domain constraints.
6. Keep all assertion conditions valid on all paths and do not use fixed test
   vectors in place of universal assertions.

In `proof_notes.md`, briefly explain how each obligation maps to the public
policy, how the symbolic domain covers the interface contract, and confirm no
implementation internals or vulnerability-specific constants were used.

Return a compact handoff naming the files created and any blockers.
