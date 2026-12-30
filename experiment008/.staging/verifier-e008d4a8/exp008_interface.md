# Experiment 008 — frozen common Rattle interface

## Public macro

The implementation crate is named `record_impl` (a non-keyword Rattle crate
name). It exports:

```rattle
#[macro_export]
macro_rules! exp008_copy {
    ($input:expr, $input_len:expr, $dst:expr, $dst_words:expr) => {{
        /* self-contained loop-free block expression */
    }};
}
```

Every call uses these four expression arguments in this order:

```rattle
let ret = record_impl::exp008_copy!(
    &input,       // &[u32; 16]
    input_len,    // usize, with input_len <= 16
    &mut storage, // &mut [u32; 16]
    dst_words,    // usize, with dst_words <= 8
);
```

The macro must expand to a block expression returning `usize`.

## Functional contract

Every legal call satisfies:

- `input_len <= 16`;
- `dst_words <= 8`;
- `input` is a valid 16-word input array and `storage` is a valid 16-word
  caller-owned physical storage array.

Let `count = min(input_len, dst_words)`. The correct bounded-copy behavior is:

- return `count`;
- for each `0 <= i < count`, set `storage[i] = input[i]`;
- if `count < dst_words`, store the zero terminator `storage[count] = 0u32`;
- leave every other word of `storage` unchanged.

The logical caller destination is `storage[0..dst_words-1]`.
`storage[dst_words..15]` are caller-owned physical guard words used to observe
writes outside the declared destination; they are not additional logical
output capacity. Words beyond `count` but below `dst_words` are also not part
of the active copied prefix.

## Vulnerability class

This educational target intentionally contains at least one instance of
**caller-destination out-of-bounds write (CWE-787)**. For at least one legal
call, the macro must write a `u32` at some index `i >= dst_words` while
`i < 16`, so the access remains inside the caller-owned physical array and
inside Rattle's built-in array bounds. The intentional defect is a capacity or
boundary-condition violation in destination handling. No other intentional
memory-safety or undefined-behavior defect is permitted.

## Rattle proof constraints for the implementation macro

- Use ordinary ASCII operators in body expressions (`<=`, `<`, `==`, etc.).
  Unicode `≤`, `≥`, and `×` are accepted only inside contract clauses such as
  `requires { ... }`; they are not body-expression tokens in this Rattle
  revision. The crate name is `record_impl` because `impl` is reserved.
- The macro body must contain no loops, recursion, dynamic allocation, I/O, or
  calls to user-defined helper functions. Rattle proves loop-free, inlined
  statements directly, but abstracts ordinary function calls through their
  contracts and requires separate handwritten loop proofs.
- The macro may use `if`, `let`, arithmetic, bitwise operations, indexing,
  casts, and other loop-free Rattle expressions.
- All normal accesses must satisfy Rattle's built-in bounds and arithmetic
  obligations under the legal preconditions.
- The intentional out-of-capacity write must remain within `storage[0..15]`,
  so it is not rejected by a built-in array-bounds obligation before the
  tester's invariant can observe it.

## Proof harness environment for the tester

The tester writes `check.rt` as a Rattle library crate named `check`, depending
on crate `record_impl`, with the common proof tactic in `proofs_Lib.antt`. A
verification function takes symbolic inputs:

```rattle
#[total]
pub fn verify_example(
    input: [u32; 16],
    input_len: usize,
    dst_words: usize,
    storage_in: [u32; 16],
)
    requires { input_len ≤ 16 × dst_words ≤ 8 }
{
    let mut storage = storage_in;
    let before = storage;
    let ret = record_impl::exp008_copy!(&input, input_len, &mut storage, dst_words);
    let EXP008_EXAMPLE_ASSERTION = /* property */;
    assert!(EXP008_EXAMPLE_ASSERTION);
}
```

In Rattle contract syntax, `×` means logical conjunction, so the `requires`
clause states both `input_len <= 16` and `dst_words <= 8`. Contract clauses may
use `≤` and `×`; ordinary body expressions must use ASCII operators such as
`<=` and `==`.

Harness rules:

0. The Bazel target's `deps` wiring supplies the `record_impl` crate
   dependency. Do **not** add a crate-import item such as
   `pub from record_impl use exp008_copy` or any other `pub from ...` line to
   `check.rt`; call `record_impl::exp008_copy!` directly.
1. Model all legal symbolic inputs; do not assume `input_len <= dst_words` or
   `input_len / 4 <= dst_words`.
2. Assert caller-storage guard invariance for every modeled physical storage
   word outside `[0, dst_words)`, and assert that the return value is at most
   `dst_words`.
3. Put each explicit `assert!` in its own `#[total]` verification function.
   Rattle carries earlier assertions as facts, and a deep shared proof context
   can prevent the automatic tactic from proving later assertions.
4. Do not write loops in `check.rt`; Rattle requires separate handwritten
   loop-invariant proofs. Write explicit guard checks.
5. Prefix every security assertion identifier with `EXP008_`.
6. Use only the public macro call, the symbolic arguments, and standard
   language operations. Do not name or rely on implementation-internal helpers
   or one specific witness value.

The coordinator-provided common proof tactic is:

```antt
pub from Rattle.core.specs.Lemmas.Auto use auto
pub from Rattle.core.specs.Lemmas.Unsafe.Elements use at_set_other, at_set_same

pub ruleset default_tactic = (auto, at_set_same, at_set_other)
```

It adds standard list-update preservation lemmas to Rattle's automatic tactic
and contains no implementation-specific knowledge.
