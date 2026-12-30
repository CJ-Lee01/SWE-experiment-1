# Sanitized functional brief — Experiment 009

The source behavior has been sanitized into the following finite resolution
specification. Reproduce it faithfully. Do not infer or mention any original
challenge name, vulnerability class, or exploit.

## Legal call parameters

- `source: usize` with `source <= 2`;
- `target: usize` with `target <= 3`;
- `ledger: &mut [u32; 4]`, a valid caller-owned ledger array with arbitrary
  initial contents.

## Finite resolution behavior

1. Resolve a token code from the source slot:
   - `source == 0` resolves to token `7u32`;
   - `source == 1` resolves to token `0u32` (this exact stored value is
     intentional in the source behavior; do not replace it with `12u32`);
   - otherwise (legal `source == 2`) resolves to token `9u32`.
2. Determine whether the requested target is restricted for this token:
   - targets `0`, `1`, and `2` are unrestricted;
   - target `3` is restricted when the resolved token is one of
     `{7u32, 12u32, 9u32, 15u32}`;
   - otherwise target `3` is not restricted for this token.
3. If the target is restricted:
   - leave `ledger` unchanged;
   - return `0u32`.
4. Otherwise:
   - write `ledger[target] = 1u32`;
   - return `1u32`.

The result must be a self-contained loop-free block expression. Use only
ASCII comparison operators in body expressions. Do not add checks beyond the
legal preconditions; for example, do not reject `source == 1` or alter its
resolved token.

## Required macro form

```rattle
#[macro_export]
macro_rules! exp009_resolve {
    ($source:expr, $target:expr, $ledger:expr) => {{
        /* your loop-free block expression here */
    }};
}
```
