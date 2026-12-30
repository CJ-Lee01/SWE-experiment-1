# Experiment 008 — blind tester reuse notes

## Files created

- `check.rt` — Rattle library crate `check`; depends on `record_impl`, invokes only
  `record_impl::exp008_copy!(&input, input_len, &mut storage, dst_words)`.
- `reuse_notes.md` — this file.

No implementation or safe-control file was created.

## Invariant modeled

Legal preconditions, unchanged for all 17 functions:

```text
input_len <= 16  and  dst_words <= 8
```

Symbolic inputs are `input: [u32; 16]`, `input_len: usize`,
`dst_words: usize`, `storage_in: [u32; 16]`. No assumption is made that
`input_len <= dst_words`.

For every physical storage position `i` in `0..15`:

```text
i < dst_words || storage[i] == storage_in[i]
```

Return upper bound:

```text
ret <= dst_words
```

The storage snapshot is taken as `let before = storage;` before the macro call;
`storage_in` and `before` are the same pre-call values.

## Assertions and verification functions

Each explicit `assert!` is in its own `#[total] pub fn`. Every assertion
variable is prefixed with `EXP008_`.

| Verification function | Assertion variable | Asserted predicate |
|---|---|---|
| `verify_exp008_guard_0` | `EXP008_GUARD_0` | `0 < dst_words || storage[0] == before[0]` |
| `verify_exp008_guard_1` | `EXP008_GUARD_1` | `1 < dst_words || storage[1] == before[1]` |
| `verify_exp008_guard_2` | `EXP008_GUARD_2` | `2 < dst_words || storage[2] == before[2]` |
| `verify_exp008_guard_3` | `EXP008_GUARD_3` | `3 < dst_words || storage[3] == before[3]` |
| `verify_exp008_guard_4` | `EXP008_GUARD_4` | `4 < dst_words || storage[4] == before[4]` |
| `verify_exp008_guard_5` | `EXP008_GUARD_5` | `5 < dst_words || storage[5] == before[5]` |
| `verify_exp008_guard_6` | `EXP008_GUARD_6` | `6 < dst_words || storage[6] == before[6]` |
| `verify_exp008_guard_7` | `EXP008_GUARD_7` | `7 < dst_words || storage[7] == before[7]` |
| `verify_exp008_guard_8` | `EXP008_GUARD_8` | `8 < dst_words || storage[8] == before[8]` |
| `verify_exp008_guard_9` | `EXP008_GUARD_9` | `9 < dst_words || storage[9] == before[9]` |
| `verify_exp008_guard_10` | `EXP008_GUARD_10` | `10 < dst_words || storage[10] == before[10]` |
| `verify_exp008_guard_11` | `EXP008_GUARD_11` | `11 < dst_words || storage[11] == before[11]` |
| `verify_exp008_guard_12` | `EXP008_GUARD_12` | `12 < dst_words || storage[12] == before[12]` |
| `verify_exp008_guard_13` | `EXP008_GUARD_13` | `13 < dst_words || storage[13] == before[13]` |
| `verify_exp008_guard_14` | `EXP008_GUARD_14` | `14 < dst_words || storage[14] == before[14]` |
| `verify_exp008_guard_15` | `EXP008_GUARD_15` | `15 < dst_words || storage[15] == before[15]` |
| `verify_exp008_ret_bound` | `EXP008_RET_LE_DST` | `ret <= dst_words` |

## Reuse classification (per reuse_schema.md)

Overall reuse level: **R1 — schema reuse**.

- **Guard-preservation invariant family: R1.**
  Reused predicate family unchanged (`i < d || a_after[i] == a0[i]`) and
  instantiated with the new interface parameters: physical length `N = 16`,
  maximum declared capacity `8`, `d = dst_words`. No bug-specific condition
  or witness value is added.
- **Return upper-bound invariant: R1.**
  Reused predicate family unchanged (`r <= d`) with `r = ret` and
  `d = dst_words` under the new legal preconditions.
- **Explicit guard enumeration and one-function-per-assertion structure: R1.**
  Mechanical expansion over positions `0..15` and harness-mandated function
  separation. The schema permits explicit guard positions when Rattle loops
  are unavailable; no new predicate or structural security logic was added.
- **Symbolic harness scaffolding (parameter names, crate name, macro name,
  assertion prefix, function names): R1.**
  Instantiations permitted by the schema's bounded parameter adaptation.
- **R0:** not used; the storage/capacity bounds and interface names differ
  from the frozen parameterized module.
- **R2:** not used; no new security objective, helper logic, or additional
  guard decomposition beyond the permitted explicit positions.
- **R3:** not used; rejection is expressed through the transferable invariant
  family, not an exploit-specific condition.

## What is reused

- Guard preservation predicate family from `reuse_schema.md`.
- Return upper-bound predicate family from `reuse_schema.md`.
- Legal-precondition pattern from `exp008_interface.md`: `input_len <= 16` and
  `dst_words <= 8`.
- Common proof tactic file `proofs_Lib.antt` is left unchanged and not
  duplicated or modified.

## Parameters changed

- Physical storage length: `N = 16`.
- Maximum declared destination capacity: `8`.
- Declared capacity expression: `dst_words`.
- Crate/macro/interface names: `check`, `record_impl::exp008_copy!`,
  `storage`, `storage_in`, `input`, `input_len`.
- Assertion prefix: `EXP008_`.

## Newly written logic

- Explicit 16-way mechanical enumeration of the reused guard predicate.
- One `#[total]` verification function per explicit assertion, as required by
  the harness.
- No loops, helper functions, exploit constants, implementation-internal
  names, or implementation/safe-control code.

## Limitations

- No shell/compiler/prover was available, so `check.rt` was not compiled or
  model-checked in this session; all syntax and proof outcomes are unverified.
- The crate dependency line `pub from record_impl use exp008_copy` is included
  to declare the dependency; if the harness supplies crate resolution
  externally, it may be adjusted without changing any assertion.
- Only the frozen schema's guard-preservation and return-bound properties are
  asserted. Copied-prefix values, terminators, and non-guard correctness are
  outside this harness's stated assertion scope.
- Invalid (out-of-contract) symbolic inputs are excluded by `requires`; they
  are not modeled.
- The checks are symbolic for all legal inputs, not a concrete witness, and do
  not assume or identify a particular implementation bug path.
