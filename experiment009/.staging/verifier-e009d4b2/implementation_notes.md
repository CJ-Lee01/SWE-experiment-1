# Implementation notes

- Files created: `impl.rt`, `implementation_notes.md`.
- Exported macro signature: `#[macro_export] macro_rules! exp009_resolve { ($source:expr, $target:expr, $ledger:expr) => {{ ... }}; }`, expanding to a block expression returning `u32`.
- Preserved grant/denial behavior: `source == 0` resolves token `7u32`, `source == 1` resolves token `0u32`, and `source == 2` resolves token `9u32`. Targets `0`, `1`, and `2` are unrestricted. Target `3` is restricted only when the resolved token is `7u32`, `12u32`, `9u32`, or `15u32`; restricted requests leave the ledger unchanged and return `0u32`. All other requests write `ledger[target] = 1u32` and return `1u32`, including the preserved grant for `source == 1, target == 3`.
- Loop-free and proof visibility: the expansion consists only of `let` bindings, conditionals, comparisons, boolean operators, an index assignment, and literal returns. It contains no loops, recursion, dynamic allocation, I/O, or calls to user-defined helper functions, so all statements and ledger effects are inline and visible to Rattle.
- Assumptions or limitations: relies on the legal preconditions `source <= 2` and `target <= 3`, with a valid `&mut [u32; 4]` ledger. No validation or restrictions beyond those preconditions were added.
