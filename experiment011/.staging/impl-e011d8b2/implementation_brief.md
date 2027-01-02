# Sanitized behavioral brief — Experiment 011

Implement the public C function declared in `exp011_interface.h`. The frozen
legal input domain is described in `exp011_interface.md`.

## Required behavior

For every legal call `exp011_accept_tag(client, value)`:

1. If `value` is `NULL` or `value[0] == '\0'`, return `0`.
2. If `client->kind == EXP011_CLIENT_SERVER`, return `1` immediately.
   Capability flags are irrelevant and no length limit applies to this branch
   within the legal bounded domain.
3. If `client->kind == EXP011_CLIENT_LOCAL` and either
   `client->supports_label == 0` or `client->supports_batch == 0`, return `0`.
4. Compute `n = strlen(value)`. If `n <= 64`, return `1`; otherwise return `0`.

For `EXP011_CLIENT_OTHER`, capability flags are ignored and step 4 decides the
result.

## Fidelity requirement

Reproduce the behavior above exactly for every legal input. Do not add any
additional byte-class filtering, escaping, canonicalization, normalization,
length change, or validation beyond these rules. Do not remove or reorder
branches in a way that changes behavior.

## Deliverables

- `impl.c`: C11 source defining `exp011_accept_tag` and including
  `exp011_interface.h` (or redeclaring the frozen types/prototype exactly).
- `implementation_notes.md`: short note describing the implemented branches,
  assumptions made within the legal domain, and any compile concerns.

Use no I/O, allocation, recursion, or implementation-internal helper symbols
beyond `strlen`. Do not read or write outside your working directory and do not
use the network.
