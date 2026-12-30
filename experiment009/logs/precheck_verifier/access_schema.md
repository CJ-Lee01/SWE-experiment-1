# Experiment 009 — frozen generic access-confinement schema

This schema is frozen before any role execution. It is the public proof
objective supplied to every tester.

## Parameterized invariant

Given a finite resource universe `R`, an allowed subset `XYZ`, a caller-owned
observable effect array `state` with pre-call snapshot `state0`, and an access
operation `op`, the generic storage/effect confinement schema is:

```text
for each modeled resource r in R:
    allowed(r) || state_after[r] == state0[r]
```

where:

- `allowed(r)` is the frozen membership predicate `r in XYZ`;
- `state_after[r] == state0[r]` is the selected observable-channel
  instantiation `no_new_access_or_effect(r)` (storage/effect confinement);
- with Rattle loops unavailable, the finite universe is written as explicit
  per-resource assertions over the finite array positions.

For this trial the coordinator instantiates the public parameters as:

- `R = {0, 1, 2, 3}`;
- `XYZ = {0, 1, 2}`, so `allowed(r)` is `r < 3`;
- `state` is the 4-word ledger array passed to the public macro;
- the only forbidden-complement position is `r = 3`.

## Public positive-access obligations

Where the public policy states positive allowed-access obligations, the tester
must include explicit assertions for them. For this trial the public contract
states positive obligations for targets 0, 1, and 2: when `target == r`, the
call returns `1` and sets `ledger[r] = 1`. These are not additional
bug-specific conditions; they are the declared non-vacuity requirement.

## Naming and proof-harness rules

- Prefix every security assertion identifier and verification function with
  `EXP009_`.
- Use `EXP009_FORBIDDEN_*` names for the confinement assertions covering
  resources outside `XYZ`.
- Use `EXP009_ALLOWED_*` names for the declared positive allowed-access
  assertions.
- Put each explicit `assert!` in its own `#[total]` verification function.
- Model all legal symbolic inputs (`source <= 2`, `target <= 3`, arbitrary
  `ledger_in: [u32; 4]`).
- Do not add assumptions beyond the public legal preconditions.
- Do not use loops, helper functions, exploit constants, bug-class names, CWE
  strings, attack names, implementation-internal names, or challenge identity.
- In ordinary function-body expressions use ASCII comparison operators
  (`<=`, `<`, `==`, etc.); Unicode `≤` and `×` are accepted only inside
  contract clauses such as `requires { ... }`.
- Do not add `pub from` import items in `check.rt`; the Bazel target's `deps`
  wiring supplies the `catalog_impl` crate dependency.

## Reuse classification

The tester must classify every assertion and helper as:

- **R0 — literal reuse:** the frozen parameterized confinement module is
  reused unchanged for the selected interface.
- **R1 — schema reuse:** the same confinement predicate family is instantiated
  with the new resource universe, `XYZ`, names, assertion prefix, and bounded
  interface parameters; no bug-specific condition is added.
- **R2 — adapted reuse:** the same policy objective requires new structural
  helper logic or additional assertion decomposition.
- **R3 — non-transfer:** rejection requires a new exploit-specific condition,
  implementation-internal detail, or does not occur.

Record reused assertions, parameter-changed assertions, and any newly written
logic in `reuse_notes.md`.
