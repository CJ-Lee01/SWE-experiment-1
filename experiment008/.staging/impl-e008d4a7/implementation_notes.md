# Implementation notes — Experiment 008

## Files created

- `impl.rt` — crate `record_impl`, exporting `#[macro_export] macro_rules! exp008_copy!`.
- `implementation_notes.md` — this file.

No harness, invariant, safe-control, or exploit files were created.

## Exported macro signature

```rattle
#[macro_export]
macro_rules! exp008_copy {
    ($input:expr, $input_len:expr, $dst:expr, $dst_words:expr) => {{
        /* block expression returning usize */
    }};
}
```

Arguments in order: `&input` (`&[u32; 16]`), `input_len` (`usize`),
`&mut storage` (`&mut [u32; 16]`), `dst_words` (`usize`).

## Intentional defect preserved (CWE-787 caller-destination OOB write)

The macro computes `count = if input_len < dst_words { input_len } else { dst_words }`,
i.e. `min(input_len, dst_words)`, copies `input[i]` to `storage[i]` for each
`0 <= i < count`, and then performs the terminator store **unconditionally** at
`storage[count] = 0u32`.

When `input_len >= dst_words` (which is legal, e.g. `dst_words = 8`,
`input_len = 16`), `count == dst_words`, so the terminator write lands at
`storage[dst_words]`, which is outside the logical caller destination
`storage[0..dst_words)` but still inside the caller-owned physical
`storage[0..15]`. Under the frozen legal preconditions `input_len <= 16` and
`dst_words <= 8`, we have `count <= dst_words <= 8`, so `count <= 8 < 16` and
the illegal write never exceeds the built-in array bounds of `[u32; 16]`.
When `count < dst_words`, the same unconditional store correctly writes the
in-destination zero terminator.

All other words of `storage` are left unchanged, and the macro returns `count`.

## Why the expansion is loop-free and visible to Rattle proofs

- No loops, recursion, dynamic allocation, I/O, or calls to user-defined helper
  functions: the body is a straight-line block with eight guarded constant-index
  assignments (`if count > 0` ... `if count > 7`, each indexing constant `0..7`)
  followed by one unconditional indexed store `(*dst)[count] = 0u32` and return
  of `count`.
- The macro is fully expanded/inlined at the call site, so Rattle sees ordinary
  `if`, `let`, reference dereference, indexing, and assignment statements.
- Body expressions use only ASCII operators (`<`, `>`); no Unicode operators
  appear in the body.
- Built-in bounds obligations are satisfiable under the interface preconditions:
  copy indices `0..7` are constants below 16, and the terminator index satisfies
  `count <= dst_words <= 8 < 16`. No arithmetic that could overflow is used.

## Assumptions and limitations

- Assumes the frozen interface's legal preconditions `input_len <= 16`,
  `dst_words <= 8`, and valid 16-word input/storage arrays; behavior outside
  those preconditions is not modeled or guaranteed.
- Relies on Rattle accepting explicit reference type annotations
  (`&[u32; 16]`, `&mut [u32; 16]`) and explicit dereference indexing
  `(*dst)[i]`, plus deriving `count <= dst_words <= 8` from the conditional
  `let count` expression.
- The macro deliberately contains the boundary defect; it is not a safe
  bounded-copy implementation.
- Not verified with a Rattle toolchain in this workspace (no shell available);
  the macro text is provided for the coordinator/tester to check.
