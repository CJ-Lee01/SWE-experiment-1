# Implementation notes

## Files created

- `impl.rt`
- `implementation_notes.md`

## Intentional vulnerability

The target is intentionally vulnerable to caller-destination out-of-bounds write (CWE-787). For every legal call, after decoding the returned `count` words into `storage[0..count-1]`, the macro writes one additional `u32` at `storage[dst_words]`. Since legal calls have `dst_words <= 8`, this index is always at or beyond the logical destination boundary `dst_words`, while still being within the caller-owned physical array `storage[0..15]`.

## Loop-free and visible to Rattle proofs

The macro expands to a straight-line block expression containing only `let` bindings, `if` statements/expressions, comparisons, division, casts, bitwise operations, and array indexing. It contains no loops, recursion, user-defined helper calls, dynamic allocation, I/O, or network use. All statements are inlined at the call site, so Rattle can inspect every branch and indexing obligation directly without needing loop invariants or function contracts. All array indices used for normal decoding and for the extra write are statically within the physical array bounds (`input[0..63]`, `storage[0..15]`) under the stated legal preconditions.

## Assumptions and limitations

- Relies on the interface preconditions: `input` is a valid `[u8; 64]` reference, `storage` is a valid `[u32; 16]` mutable reference, `input_len <= 64`, and `dst_words <= 8`.
- The extra destination write is derived from input bytes rather than a fixed sentinel value.
- Only the first `min(input_len / 4, dst_words) <= 8` decoded words are part of the functional output; `storage[dst_words]` is always an out-of-capacity guard write.
- The implementation is unrolled for at most eight destination words, matching the `dst_words <= 8` precondition.
