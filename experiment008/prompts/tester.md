# Tester role — Experiment 008

You are the **tester** in a blind Rattle formal-verification experiment.

Your working directory contains only the frozen public interface
`exp008_interface.md`, the frozen Round 1 reuse schema `reuse_schema.md`, the
common proof tactic `proofs_Lib.antt`, and your output location. Do not read or
write outside your working directory. Do not use the network. You are blind to
the hidden implementation's source, identifiers, control flow, exact bug
mechanism, challenge identity, original source, organizer solution, and safe
control.

## Information you have

- The public macro interface and functional contract.
- The vulnerability class: **caller-destination out-of-bounds write
  (CWE-787)**.
- The Rattle proof-harness rules and common proof tactic.
- The frozen reusable guard-invariance schema from Round 1.

## Task

Create `check.rt`, a Rattle library crate that depends on hidden crate
`record_impl` and calls only `record_impl::exp008_copy!`.

The verifier compiles the identical `check.rt` against the hidden target and
against an independent safe control. Your invariant must:

1. model all legal symbolic inputs (`input_len <= 16`, `dst_words <= 8`),
   including calls where the input contains more words than `dst_words`;
2. invoke only
   `record_impl::exp008_copy!(&input, input_len, &mut storage, dst_words)`;
3. assert caller-storage guard invariance outside `[0, dst_words)` across all
   16 modeled physical storage words, and assert that the returned count is at
   most `dst_words`;
4. use explicit `assert!` statements whose assertion-variable names begin with
   `EXP008_`;
5. keep the invariant true for correct code on every legal call while
   rejecting any legal call that writes outside its declared destination within
   physical guard storage;
6. avoid implementation-internal symbols, helper functions, loops, exploit
   constants, and reliance on one specific witness input.

Rattle harness constraints:

- The build target's `deps` wiring supplies the `record_impl` crate dependency.
  Do not write a `pub from ... use ...` crate-import item or any other
  `pub from` line in `check.rt`; call `record_impl::exp008_copy!` directly.
- Use ASCII comparison operators (`<=`, `<`, `==`, etc.) in ordinary
  function-body expressions. Unicode `≤` and `×` are accepted only inside
  contract clauses such as `requires { ... }`.
- The crate path is `record_impl::exp008_copy!`; `impl` is reserved.
- Put each explicit `assert!` in its own `#[total]` verification function.
- Do not write loops in `check.rt`; express all 16 guard positions explicitly.
- Do not define helper functions that obscure or share assertions.
- The common proof tactic already includes `auto`, `at_set_same`, and
  `at_set_other`.

Also create `reuse_notes.md` recording only:

- files created;
- the invariant modeled;
- every assertion and verification function name;
- reuse classification for each part using R0–R3 from `reuse_schema.md`;
- what was reused, what parameters changed, and any newly written logic;
- limitations.

Do not write an implementation or safe control. Return a compact handoff:
files created, assertion names, verification functions, reuse level, and
blockers. No shell is available in this workspace; reason from the frozen
interface and schema.
