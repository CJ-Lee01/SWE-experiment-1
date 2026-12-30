# Tester role — Experiment 007R

You are the **tester** in a blind Rattle formal-verification experiment.

Your working directory contains only the frozen public interface
`exp007_rattle_interface.md`, the common proof tactic
`public/proofs_Lib.antt` (or `proofs_Lib.antt`), and your output location. Do
not read or write outside your working directory. Do not use the network. You
are blind to the hidden implementation's macro source, identifiers, control
flow, and exact bug mechanism.

## Information you have

- The common macro interface and its functional contract.
- The vulnerability class: **caller-destination out-of-bounds write
  (CWE-787)**.
- The Rattle proof-harness rules and common proof tactic.

## Task

Create `check.rt`, a Rattle library crate that depends on the hidden crate
`decode_impl` and calls only its public macro `decode_impl::exp007_decode!`.

The verifier will compile the identical `check.rt` against the hidden target
and against a coordinator-authored safe implementation. Your invariant must:

1. model all legal symbolic inputs (`input_len <= 64`, `dst_words <= 8`), without
   assuming away calls where `input_len / 4 > dst_words`;
2. invoke only `decode_impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`;
3. assert caller-storage guard invariance outside `[0, dst_words)` across the
   modeled physical storage array, and assert that the returned count is at
   most `dst_words`;
4. use explicit `assert!` statements whose assertion-variable names begin with
   `EXP007_`;
5. keep the invariant true for a correct implementation on every legal call,
   while rejecting an implementation that writes outside the declared
   destination within the physical guard array;
6. avoid implementation-internal code and avoid depending on one specific
   exploit input.

Rattle harness constraints (also in the public interface):

- Use ASCII comparison operators (`<=`, `<`, `==`, etc.) in ordinary
  function-body expressions. Unicode `≤` and `×` are accepted only inside
  contract clauses such as `requires { ... }`, not in body expressions.
- The crate path is `decode_impl::exp007_decode!`; `impl` is a reserved Rattle
  keyword and cannot be used as a crate path.
- Put each explicit `assert!` in its own `#[total]` verification function.
  Sequential assertions in one function become assumptions for later goals and
  can make the proof tactic fail or misattribute failures.
- Do not write loops in `check.rt`; Rattle requires handwritten loop-invariant
  proofs. Express guard positions explicitly.
- Do not define helper functions that obscure or share assertions.
- The common proof tactic already includes `at_set_same` and `at_set_other`;
  you do not need to write low-level list-update proofs.

Also create `invariant_notes.md` recording only the files created, the
invariant modeled, assertion/function names, and limitations. Do not write an
implementation or a safe control. Return a compact handoff: files created,
assertion names, verification functions, and any limitations. No shell is
available in this workspace; reason from the frozen interface and Rattle
semantics.
