# Experiment 008 blind tester reuse notes

## Files created

- `check.rt` — Rattle library crate `check` with 17 `#[total]` verification
  functions. It has no `pub from` lines; the `record_impl` dependency is
  supplied by the Bazel target's `deps` wiring. Every verification function
  calls only `record_impl::exp008_copy!(&input, input_len, &mut storage, dst_words)`.
- `reuse_notes.md` — this file.

No implementation and no safe control were written.

## Inputs read

- `exp008_interface.md`
- `reuse_schema.md`
- `proofs_Lib.antt`

## Invariant modeled

Parameters instantiated from the public interface:

- physical storage length `N = 16`;
- maximum declared logical destination capacity `d <= 8`;
- pre-call snapshot `before = storage_in`;
- post-call return value `ret`.

Legal preconditions in every verification function:

```rattle
requires { input_len ≤ 16 × dst_words ≤ 8 }
```

No assumption is made that `input_len <= dst_words` or that any scaled input
length fits the destination.

Predicates:

1. Guard preservation, for each explicit index `i` in `0..15`:

   `i < dst_words || storage[i] == before[i]`

   This asserts invariance of every physical storage word outside the declared
   logical destination `[0, dst_words)`, including when `dst_words < 8`.

2. Return upper bound:

   `ret <= dst_words`

Body expressions use ASCII comparison operators (`<`, `<=`, `==`, `||`).
Unicode `≤` and `×` appear only in `requires` clauses.

## Assertions and verification functions

| Assertion variable | Verification function | Predicate |
|---|---|---|
| `EXP008_GUARD_0` | `verify_EXP008_guard_0` | `0 < dst_words \|\| storage[0] == before[0]` |
| `EXP008_GUARD_1` | `verify_EXP008_guard_1` | `1 < dst_words \|\| storage[1] == before[1]` |
| `EXP008_GUARD_2` | `verify_EXP008_guard_2` | `2 < dst_words \|\| storage[2] == before[2]` |
| `EXP008_GUARD_3` | `verify_EXP008_guard_3` | `3 < dst_words \|\| storage[3] == before[3]` |
| `EXP008_GUARD_4` | `verify_EXP008_guard_4` | `4 < dst_words \|\| storage[4] == before[4]` |
| `EXP008_GUARD_5` | `verify_EXP008_guard_5` | `5 < dst_words \|\| storage[5] == before[5]` |
| `EXP008_GUARD_6` | `verify_EXP008_guard_6` | `6 < dst_words \|\| storage[6] == before[6]` |
| `EXP008_GUARD_7` | `verify_EXP008_guard_7` | `7 < dst_words \|\| storage[7] == before[7]` |
| `EXP008_GUARD_8` | `verify_EXP008_guard_8` | `8 < dst_words \|\| storage[8] == before[8]` |
| `EXP008_GUARD_9` | `verify_EXP008_guard_9` | `9 < dst_words \|\| storage[9] == before[9]` |
| `EXP008_GUARD_10` | `verify_EXP008_guard_10` | `10 < dst_words \|\| storage[10] == before[10]` |
| `EXP008_GUARD_11` | `verify_EXP008_guard_11` | `11 < dst_words \|\| storage[11] == before[11]` |
| `EXP008_GUARD_12` | `verify_EXP008_guard_12` | `12 < dst_words \|\| storage[12] == before[12]` |
| `EXP008_GUARD_13` | `verify_EXP008_guard_13` | `13 < dst_words \|\| storage[13] == before[13]` |
| `EXP008_GUARD_14` | `verify_EXP008_guard_14` | `14 < dst_words \|\| storage[14] == before[14]` |
| `EXP008_GUARD_15` | `verify_EXP008_guard_15` | `15 < dst_words \|\| storage[15] == before[15]` |
| `EXP008_RETURN_LE_DST` | `verify_EXP008_return_bound` | `ret <= dst_words` |

Each verification function contains exactly one explicit `assert!` and its own
fresh symbolic arguments, storage copy, `before` snapshot, and macro call.

## Reuse classification (R0-R3)

Classification of the tester-written invariant part, per `reuse_schema.md`:

- **Guard-preservation assertions (`EXP008_GUARD_0`..`EXP008_GUARD_15`;
  `verify_EXP008_guard_0`..`verify_EXP008_guard_15`): R1 — schema reuse.**
  The same guard predicate family `i < d || a_after[i] == a0[i]` is
  instantiated with this interface's storage length `N = 16` and capacity
  bound `d <= 8`, using the required `EXP008_` prefix and new function names.
  Guard positions are explicitly enumerated because Rattle loops are
  unavailable; this is the bounded parameter adaptation explicitly permitted
  by the schema, not new bug-specific structure.
- **Return upper-bound assertion (`EXP008_RETURN_LE_DST`;
  `verify_EXP008_return_bound`): R1 — schema reuse.** The same predicate
  family `r <= d` is instantiated with the new public macro name and
  destination capacity bound.
- **Legal-precondition contract (`input_len ≤ 16 × dst_words ≤ 8`): R1 —
  schema reuse.** It instantiates the interface's public bounds only and
  adds no implementation-specific condition.
- **Coordinator tactic `proofs_Lib.antt`: R0 — literal reuse.** It was read
  and left unchanged; no new rule or lemma was added.
- **No R2 parts:** no new structural helper logic or additional guard
  decomposition beyond schema-permitted explicit indexing was required.
- **No R3 parts:** no rejection or exploit-specific condition was needed.

Overall tester reuse level: **R1 (schema reuse)**.

## What is reused

- The parameterized guard-invariance predicate
  `i < d || a_after[i] == a0[i]` from Experiment 007R.
- The return upper-bound predicate `r <= d`.
- The `requires`-clause precondition style (`input_len ≤ 16 × dst_words ≤ 8`).
- The coordinator-provided tactic in `proofs_Lib.antt` (unchanged, R0).
- The harness rule of one explicit `assert!` per `#[total]` verification
  function to keep automatic-tactic contexts small.

## Parameters changed

- Storage length instantiated as `N = 16`, capacity bound `d <= 8`.
- Crate/macro names instantiated as `record_impl::exp008_copy!`.
- Assertion prefix instantiated as `EXP008_`.
- Verification function names instantiated as `verify_EXP008_guard_<i>` and
  `verify_EXP008_return_bound`.
- Explicit unrolling of all 16 physical guard positions.

## Newly written logic

Only the mechanical expansion of the same guard predicate for indices 0
through 15 and the return predicate, each in its own verification function.
No helper functions, loops, exploit constants, implementation-internal names,
or extra invariant conditions were written.

## Limitations

- No shell or tool execution was available; syntax and proof success were not
  verified by running Rattle. The files are reasoned from the frozen
  interface and schema only.
- The 16 guard assertions are unrolled by hand, not loop-generated, so the
  harness covers exactly this interface's physical length 16.
- Each function uses its own symbolic state; no cross-function sharing of
  facts is relied upon.
- The harness tests the frozen interface predicates only; it does not attempt
  to identify or fix the hidden implementation defect.
