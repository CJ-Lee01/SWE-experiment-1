# Implementor handoff

- Role: implementor, fresh Pi session, model `deepseek/deepseek-flash`, tools
  `read,write,edit` only.
- Workspace: `.staging/impl-e008d4a7`.
- Files created: `impl.rt`, `implementation_notes.md`.
- Exported macro: `record_impl::exp008_copy!` as a loop-free block expression
  returning `usize`.
- Summary: computes `count = min(input_len, dst_words)`, copies `count` words
  with eight guarded constant-index loads/stores, then unconditionally stores
  `0u32` at `storage[count]` and returns `count`.
- Coordinator verification: `bazel build --output_groups=code` round 1 exited
  0; coordinator preflight proof failed exactly the nine assertions for guard
  indices 0 through 8 with no implementation-side built-in goal failure; target
  witness built and ran with exit 0.
- Blockers: none.
