# Tester notes completion handoff

- Model: `deepseek/deepseek-flash`
- Working directory: `experiment007-rattle/.staging/tester-6d7d8b54`
- Tool allowlist: `read,write,edit`
- Exit: `0`
- Runtime: `9.5s`
- Usage: total=18016 input=3082 output=1366 cacheRead=13568 cost=$0.002645
- Reason for follow-up: the initial tester run omitted the required `invariant_notes.md`.

## Final output

```text
Created `invariant_notes.md` only; `check.rt` unchanged.

- **Invariant modeled**: storage guard invariance for indices `k >= dst_words` (`k` 0..7 conditional on `dst_words <= k`, `k` 8..15 unconditional), plus return bound `ret <= dst_words`.
- **Assertions**: `EXP007_GUARD_0_ASSERTION`..`EXP007_GUARD_15_ASSERTION`, `EXP007_RETURN_AT_MOST_DST_WORDS_ASSERTION`.
- **Verifiers**: `verify_exp007_guard_0`..`verify_exp007_guard_15`, `verify_exp007_return_bound`.
- **Limitations**: no in-range decoding correctness/content check, no return lower bound, no input-mutation model; fixed array sizes/precondition only; static reading only, no verification run.
```
