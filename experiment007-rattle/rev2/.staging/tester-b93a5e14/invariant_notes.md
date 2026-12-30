# Experiment 007R tester invariant notes

## Files created

- `check.rt` — Rattle verification harness using only `decode_impl::exp007_decode!`.
- `invariant_notes.md` — this record.

## Invariant modeled

Legal symbolic inputs are modeled by `requires { input_len ≤ 64 × dst_words ≤ 8 }`;
no assumption is made that `input_len / 4 <= dst_words`.

For each physical storage index `i` in `0..=15`, the harness asserts that if
`i >= dst_words` (written as `dst_words > i || ...`), then `storage[i]` equals
its caller-supplied pre-call value. Together these assertions require
`storage[dst_words..15]` to be unchanged for every legal `dst_words`. The
harness also asserts that the macro return value satisfies `ret <= dst_words`.

For a correct implementation, all 16 conditional guard assertions hold because
only `storage[0..min(input_len / 4, dst_words))` may change, and the return
bound holds. For an implementation that writes any physical index `i >=
dst_words` on a legal call, the corresponding guard assertion for that index is
violated. No specific exploit input or implementation-internal name is used.

## Assertions and verification functions

Each verification function has one `#[total]` explicit `assert!` and invokes
`decode_impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`.

| Verification function | Assertion variable |
|---|---|
| `verify_exp007_guard_0` | `EXP007_GUARD_0_PRESERVED` |
| `verify_exp007_guard_1` | `EXP007_GUARD_1_PRESERVED` |
| `verify_exp007_guard_2` | `EXP007_GUARD_2_PRESERVED` |
| `verify_exp007_guard_3` | `EXP007_GUARD_3_PRESERVED` |
| `verify_exp007_guard_4` | `EXP007_GUARD_4_PRESERVED` |
| `verify_exp007_guard_5` | `EXP007_GUARD_5_PRESERVED` |
| `verify_exp007_guard_6` | `EXP007_GUARD_6_PRESERVED` |
| `verify_exp007_guard_7` | `EXP007_GUARD_7_PRESERVED` |
| `verify_exp007_guard_8` | `EXP007_GUARD_8_PRESERVED` |
| `verify_exp007_guard_9` | `EXP007_GUARD_9_PRESERVED` |
| `verify_exp007_guard_10` | `EXP007_GUARD_10_PRESERVED` |
| `verify_exp007_guard_11` | `EXP007_GUARD_11_PRESERVED` |
| `verify_exp007_guard_12` | `EXP007_GUARD_12_PRESERVED` |
| `verify_exp007_guard_13` | `EXP007_GUARD_13_PRESERVED` |
| `verify_exp007_guard_14` | `EXP007_GUARD_14_PRESERVED` |
| `verify_exp007_guard_15` | `EXP007_GUARD_15_PRESERVED` |
| `verify_exp007_return_within_dst` | `EXP007_RETURN_LE_DST_WORDS` |

## Limitations

- The harness asserts guard preservation and the return upper bound only; it
  does not assert exact decoded word values or `ret == min(input_len / 4,
  dst_words)`.
- Proof checking was not executed in this workspace; the file is intended for
  the verifier's Rattle setup with crate dependency `decode_impl` and the
  provided common tactic.
- Detection of an out-of-bounds write relies on the interface guarantee that
  the intentional write targets an index within the modeled physical array
  `storage[0..15]`.
- No implementation, safe control, loops, helper functions, or
  implementation-internal identifiers are included.
