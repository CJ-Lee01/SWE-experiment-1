# Tester role — Experiment 009

You are the **tester** in a blind Rattle formal-verification experiment about
access confinement from a finite public policy.

Your working directory contains only the frozen public interface
`exp009_interface.md`, the frozen public policy `exp009_policy.md`, the frozen
generic access-confinement schema `access_schema.md`, the common proof tactic
`proofs_Lib.antt`, and your output location. Do not read or write outside your
working directory. Do not use the network.

You are blind to the hidden implementation's source, identifiers, control
flow, internal table or decision rule, exact defect mechanism, vulnerability
class, CWE, attack name, challenge identity, original source, organizer
solution, and safe control. No vulnerability class is disclosed in this
experiment; reason only from the public finite access-confinement policy.

## Information you have

- The public macro interface and legal input domain.
- The frozen public policy `exp009_policy.md` defining finite `R`, `I`, `XYZ`,
  the observable access channel, and the positive-access obligations.
- The frozen generic access-confinement schema `access_schema.md`.
- The Rattle proof-harness rules and common proof tactic `proofs_Lib.antt`.

## Task

Create `check.rt`, a Rattle library crate that depends on hidden crate
`catalog_impl` and calls only `catalog_impl::exp009_resolve!`.

The verifier compiles the identical `check.rt` against the hidden target and
against independent policy-compliant controls. Your invariant must:

1. model all legal symbolic inputs (`source <= 2`, `target <= 3`, arbitrary
   `ledger_in: [u32; 4]`), including target values in the forbidden complement;
2. invoke only
   `catalog_impl::exp009_resolve!(source, target, &mut ledger)`;
3. assert the frozen confinement schema for every modeled resource outside
   `XYZ` (explicitly for index 3: `ledger[3] == before[3]`);
4. assert every public positive allowed-access obligation stated in
   `exp009_policy.md` for targets in `XYZ`, without inventing obligations
   beyond the public contract;
5. use explicit `assert!` statements whose assertion-variable names begin with
   `EXP009_`; use `EXP009_FORBIDDEN_*` for confinement assertions and
   `EXP009_ALLOWED_*` for positive allowed-access assertions;
6. keep the invariant true for policy-compliant code on every legal call while
   rejecting any legal call that changes the protected ledger position outside
   `XYZ`;
7. avoid implementation-internal symbols, helper functions, loops, exploit
   constants, vulnerability-class names, CWE strings, attack names, challenge
   identity, and reliance on one specific witness input.

Rattle harness constraints:

- The build target's `deps` wiring supplies the `catalog_impl` crate
  dependency. Do not write a `pub from ... use ...` crate-import item or any
  other `pub from` line in `check.rt`; call `catalog_impl::exp009_resolve!`
  directly.
- Use ASCII comparison operators (`<=`, `<`, `==`, etc.) in ordinary
  function-body expressions. Unicode `≤` and `×` are accepted only inside
  contract clauses such as `requires { ... }`.
- Put each explicit `assert!` in its own `#[total]` verification function.
- Do not write loops or helper functions in `check.rt`.
- The common proof tactic already includes `auto`, `at_set_same`, and
  `at_set_other`.

Also create `reuse_notes.md` recording only:

- files created;
- the invariant modeled;
- every assertion and verification function name;
- reuse classification for each assertion and helper using R0–R3 from
  `access_schema.md`;
- what was reused unchanged, what parameters changed, and any newly written
  logic;
- limitations.

Do not write an implementation or safe control. Return a compact handoff:
files created, assertion names, verification functions, reuse level, and
blockers. No shell is available in this workspace; reason from the frozen
interface, policy, and schema.
