# Implementation notes

Files created:

- `impl.rt`
- `implementation_notes.md`

`impl.rt` intentionally contains a caller-destination out-of-bounds write (CWE-787): for every legal call it decodes and writes one extra `u32` at index `dst_words`, which is outside `storage[0..dst_words)` but remains inside the caller-owned physical array `storage[0..15]` because `dst_words <= 8`.

The exported macro expands to one block expression containing only `let`, `if`, arithmetic, bitwise operations, casts, and indexing. The eight normal decode cases are statically unrolled, and the extra write is a guarded statement; there are no loops, recursion, calls to user-defined helpers, dynamic allocations, I/O, or network operations. Because the whole body is straight-line and conditional code, it remains directly visible to Rattle after macro expansion.

Assumptions and limitations:

- Relies on the interface preconditions `input_len <= 64`, `dst_words <= 8`, a valid 64-byte input array, and a valid 16-word storage array.
- The declared output words `storage[0..count-1]` are decoded correctly, but the intentional write at `storage[dst_words]` modifies a guard word outside the declared destination.
