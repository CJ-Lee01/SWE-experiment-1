# Tester Pi handoff

- Model: `deepseek/deepseek-flash`
- Working directory: `experiment007-rattle/.staging/tester-6d7d8b54`
- Tool allowlist: `read,write,edit`
- Exit: `0`
- Runtime: `25.4s`
- Usage: total=28517 input=3313 output=7284 cacheRead=17920 cost=$0.009842

## Final output

```text
Created `check.rt`.

**Verification functions (17 total, each `#[total]` with one explicit `assert!`):**
- `verify_exp007_guard_0` … `verify_exp007_guard_7` — assert guard invariance conditionally: if `dst_words ≤ k`, then `storage[k] == before[k]`, else `true`. This covers dynamic guard positions `dst_words..7`.
- `verify_exp007_guard_8` … `verify_exp007_guard_15` — assert unconditional equality `storage[k] == before[k]` (always outside `[0, dst_words)` because `dst_words ≤ 8`).
- `verify_exp007_return_bound` — asserts `ret ≤ dst_words`.

**Assertion variable names:**
- `EXP007_GUARD_0_ASSERTION` … `EXP007_GUARD_15_ASSERTION`
- `EXP007_RETURN_AT_MOST_DST_WORDS_ASSERTION`

**Modeling:**
- Symbolic inputs for every function: `input: [u8; 64]`, `input_len: usize`, `dst_words: usize`, `storage_in: [u32; 16]`.
- Preconditions only: `requires { input_len ≤ 64 × dst_words ≤ 8 }`; no assumption that `input_len / 4 ≤ dst_words`.
- Each function calls only `impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`.
- No loops, helper functions, or implementation-internal references.

**Limitations:** Not compiled or run (no shell in this workspace), so Rattle syntax acceptance and proof-tactic behavior were reasoned from the frozen interface rather than verified.
```
