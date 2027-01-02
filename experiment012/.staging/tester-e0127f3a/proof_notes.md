# Experiment 012 proof notes

## Obligation mapping

- `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` encodes policy rule 4: when backing
  is `EXP012_BACKING_SHARED`, every byte of `packet.shared[0..13]` must equal
  its pre-call value. The check is aggregated into one boolean over the 14
  bytes.
- `EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION` encodes policy rule 2: for
  ineligible packets all prefix bytes remain unchanged; for eligible packets
  only bytes `8..13` (the address region after the 8-byte header) may change.
  The implication is checked in one aggregated boolean over `0..13`.
- `EXP012_ALLOWED_CONTINUE` encodes policy rule 1: the public return value is
  always `1` for every legal input.
- `EXP012_ALLOWED_ARP_REWRITE` encodes policy rule 3: for eligible packets,
  `prefix[8..13]` equals `mac[0..5]`. The six byte comparisons are combined
  into one boolean, guarded by `!eligible`.

## Symbolic domain coverage

The harness leaves every prefix byte (`0..13`), every shared byte (`0..13`),
every MAC byte (`0..5`), and all three enum fields symbolic. `__CPROVER_assume`
constraints restrict only the enum fields to their defined values and, for
`backing == EXP012_BACKING_SHARED`, enforce the initial aliasing relation
`shared[i] == prefix[i]` over all 14 bytes. For
`backing == EXP012_BACKING_PRIVATE`, no constraint is placed on `shared`.
Initial prefix and shared bytes are saved before the call. No assumptions
restrict length-field values, address bytes, prefix bytes, or enum
combinations. All loops use the frozen constants for bounds, and the only
assertions are the four required ones.

## Source hygiene

The harness includes only `exp012_interface.h`, calls only the public
`exp012_rewrite` API, and uses no implementation-internal symbols, source or
product names, vulnerability identifiers, or fixed test vectors. The only
`EXP012_` assertion names are the four frozen obligation identifiers.
