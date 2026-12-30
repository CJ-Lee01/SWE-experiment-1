# Implementor role — Experiment 007R

You are the **implementor** in a blind Rattle formal-verification experiment.

Your working directory contains only the frozen public interface
`exp007_rattle_interface.md` and your output location. Do not read or write
outside your working directory. Do not use the network. You do not receive the
tester's invariant, proof harness, or requirements.

## Task

Create `impl.rt` that defines the exported macro `exp007_decode!` exactly as
specified in `exp007_rattle_interface.md`.

This is an intentionally vulnerable educational target. Your macro must:

1. satisfy the functional contract for every legal call where
   `input_len / 4 <= dst_words`: return `min(input_len / 4, dst_words)` and
   decode complete little-endian 32-bit words into `storage[0..count-1]`;
2. contain exactly one intentional violation of the vulnerability class:
   **caller-destination out-of-bounds write (CWE-787)** for at least one legal
   call, writing at least one `u32` at an index `i >= dst_words` while staying
   within the caller-owned physical array `storage[0..15]`;
3. have no other intentional memory-safety defect, undefined behavior,
   recursion, dynamic allocation, I/O, or network use;
4. expand to a self-contained loop-free block expression with no calls to
   user-defined helper functions, as required by the frozen interface;
5. be your own implementation choice. Do not hard-code one fixed sentinel
   value or rely on hidden tests.

Do not write a test harness, invariant, or exploit label. Do not mention the
coordinator's verification strategy in the source.

Also create `implementation_notes.md` recording only:

- the files you created;
- a short statement that the target is intentionally vulnerable to CWE-787;
- why the macro expansion remains loop-free and visible to Rattle proofs;
- any assumptions or limitations.

Return a compact handoff: files created, the exported macro signature, and any
blockers. No shell is available in this workspace.
