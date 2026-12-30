# Implementor role — Experiment 008

You are the **implementor** in a blind Rattle formal-verification experiment.

Your working directory contains only the frozen public interface
`exp008_interface.md`, the sanitized `implementation_brief.md`, and your output
location. Do not read or write outside your working directory. Do not use the
network. You do not receive the tester's prompt, invariant, verifier harness,
safe control, or official exploit.

## Task

Create `impl.rt` that defines the exported macro `exp008_copy!` for crate
`record_impl`, exactly as specified in `exp008_interface.md`, and faithfully
reproduces the sanitized source operation in `implementation_brief.md`.

Requirements:

1. For legal calls, copy `min(input_len, dst_words)` input words to the start
   of caller storage and return that count.
2. Faithfully reproduce the bounded-copy terminator boundary defect: perform the
   unconditional `storage[count] = 0u32` store at the copy count, including a
   full-capacity call where that index is outside the declared destination but
   inside physical storage.
3. Use no other intentional memory-safety defect, undefined behavior,
   recursion, dynamic allocation, I/O, or network behavior.
4. Expand to a self-contained loop-free block expression with no calls to
   user-defined helper functions.
5. Do not hard-code one fixed sentinel input or rely on hidden tests.

Do not write a test harness, invariant, safe control, or exploit script. Do not
mention verification strategy or challenge identity in the source.

Also create `implementation_notes.md` recording only:

- files created;
- the intentional CWE-787 boundary mechanism preserved;
- why the expansion is loop-free and visible to Rattle proofs;
- assumptions or limitations.

Return a compact handoff: files created, exported macro signature, and
blockers. No shell is available in this workspace.
