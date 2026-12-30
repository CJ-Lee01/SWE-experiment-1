# Experiment 009 — reuse notes

## Files created

- `check.rt`
- `reuse_notes.md`

## Invariant modeled

For all legal symbolic inputs (`source <= 2`, `target <= 3`, arbitrary
`ledger_in: [u32; 4]`):

- confinement: for the protected resource `3` outside `XYZ = {0, 1, 2}`,
  `ledger_after[3] == ledger_before[3]`;
- positive allowed access:
  - when `target == 0`, `ret == 1` and `ledger_after[0] == 1`;
  - when `target == 1`, `ret == 1` and `ledger_after[1] == 1`;
  - when `target == 2`, `ret == 1` and `ledger_after[2] == 1`.

The public macro `catalog_impl::exp009_resolve!(source, target, &mut ledger)`
is the only implementation call. No implementation-internal symbols or extra
assumptions are used.

## Assertions and verification functions

| Assertion identifier | Verification function | Classification |
| --- | --- | --- |
| `EXP009_FORBIDDEN_INDEX_3` | `EXP009_verify_forbidden_index_3` | R1 — schema reuse |
| `EXP009_ALLOWED_TARGET_0` | `EXP009_verify_allowed_target_0` | R1 — schema reuse |
| `EXP009_ALLOWED_TARGET_1` | `EXP009_verify_allowed_target_1` | R1 — schema reuse |
| `EXP009_ALLOWED_TARGET_2` | `EXP009_verify_allowed_target_2` | R1 — schema reuse |

No helper functions are present.

## Reuse details

- Reused unchanged: the frozen access-confinement schema predicate family
  `allowed(r) || state_after[r] == state0[r]` and the frozen public positive
  obligations for targets `0`, `1`, and `2`; the common proof tactic
  `proofs_Lib.antt`; the public macro call form.
- Parameters changed: the finite universe `R = {0, 1, 2, 3}`, allowed subset
  `XYZ = {0, 1, 2}`, protected complement index `3`, assertion prefix
  `EXP009_`, and bounded symbolic inputs `source <= 2`, `target <= 3`,
  `ledger_in: [u32; 4]`.
- Newly written logic: explicit per-assertion `#[total]` verification
  functions wrapping the public macro call, a pre-call ledger snapshot, and
  the named assertion variables. No exploit- or implementation-specific logic
  was added.

## Limitations

- Rattle has no modeled loops here, so the finite universe is checked through
  explicit per-resource assertions rather than quantified reasoning.
- The invariant observes only the public ledger array and return code; it does
  not inspect hidden control flow, tables, or decision rules.
- The single forbidden-index obligation is index `3`; indices `0`, `1`, and
  `2` are allowed by `XYZ` and are constrained only by the declared positive
  obligations, not by extra non-public conditions.
