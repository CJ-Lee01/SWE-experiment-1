# Experiment 007R Tester Invariant Notes

## Files created
- `invariant_notes.md` (this file). No other files were created or modified.

## Invariant modeled
- **Guard invariance outside `[0, dst_words)`**: after calling `impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`, every storage index `k` with `k >= dst_words` is unchanged (`storage[k] == before[k]`). For `k` in `0..=7` the assertion is conditional on `dst_words <= k`; for `k` in `8..=15` it is unconditional.
- **Return bound**: the returned value satisfies `ret <= dst_words`.
- All verification functions carry the same precondition `requires { input_len ≤ 64 × dst_words ≤ 8 }`.

## `EXP007_*` assertions and verification functions
- Assertions: `EXP007_GUARD_0_ASSERTION` through `EXP007_GUARD_15_ASSERTION`, and `EXP007_RETURN_AT_MOST_DST_WORDS_ASSERTION`.
- Verification functions: `verify_exp007_guard_0` through `verify_exp007_guard_15`, and `verify_exp007_return_bound`.

## Limitations
- Only covers storage invariance outside `[0, dst_words)` and the upper return bound; it does not check correctness or contents of decoded words within `[0, dst_words)`, nor a lower bound on the return value.
- Does not verify that `input` is unmodified or model the individual byte-level effects of decoding.
- Uses fixed-size inputs/arrays (`[u8; 64]`, `[u32; 16]`) and is constrained to the stated precondition; behavior outside that precondition is not covered.
- The verification functions invoke only the public macro interface; the hidden implementation is not inspected.
- This notes file was prepared from static reading of `check.rt`; no proof execution or tool run was performed in this step.
