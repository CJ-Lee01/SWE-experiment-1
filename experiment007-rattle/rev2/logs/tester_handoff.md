# Tester Pi handoff (v2)

- Model: `deepseek/deepseek-flash`
- Working directory: `experiment007-rattle/rev2/.staging/tester-b93a5e14`
- Tool allowlist: `read,write,edit`
- Exit: `0`
- Runtime: `27.8s`
- Usage: total=36204 input=3501 output=7999 cacheRead=24704 cost=$0.010797

## Final output

```text
Created:

- `check.rt`
- `invariant_notes.md`

**Invariant modeled**
- `requires { input_len ≤ 64 × dst_words ≤ 8 }` only, without assuming `input_len / 4 <= dst_words`.
- For every physical index `i = 0..15`: `dst_words > i || storage[i] == before[i]`.
- Return bound: `ret <= dst_words`.
- Each assertion is isolated in its own `#[total]` function, with one `assert!` per function and no loops or helper functions.

**Verification functions and assertions**
- `verify_exp007_guard_0` → `EXP007_GUARD_0_PRESERVED`
- `verify_exp007_guard_1` → `EXP007_GUARD_1_PRESERVED`
- `verify_exp007_guard_2` → `EXP007_GUARD_2_PRESERVED`
- `verify_exp007_guard_3` → `EXP007_GUARD_3_PRESERVED`
- `verify_exp007_guard_4` → `EXP007_GUARD_4_PRESERVED`
- `verify_exp007_guard_5` → `EXP007_GUARD_5_PRESERVED`
- `verify_exp007_guard_6` → `EXP007_GUARD_6_PRESERVED`
- `verify_exp007_guard_7` → `EXP007_GUARD_7_PRESERVED`
- `verify_exp007_guard_8` → `EXP007_GUARD_8_PRESERVED`
- `verify_exp007_guard_9` → `EXP007_GUARD_9_PRESERVED`
- `verify_exp007_guard_10` → `EXP007_GUARD_10_PRESERVED`
- `verify_exp007_guard_11` → `EXP007_GUARD_11_PRESERVED`
- `verify_exp007_guard_12` → `EXP007_GUARD_12_PRESERVED`
- `verify_exp007_guard_13` → `EXP007_GUARD_13_PRESERVED`
- `verify_exp007_guard_14` → `EXP007_GUARD_14_PRESERVED`
- `verify_exp007_guard_15` → `EXP007_GUARD_15_PRESERVED`
- `verify_exp007_return_within_dst` → `EXP007_RETURN_LE_DST_WORDS`

**Limitations**
- Does not assert exact decoded word values or exact `min(input_len / 4, dst_words)` equality.
- First access to `ret` in guard functions is unused; this is harmless intended context.
- Proof checking was not run in this workspace; verification depends on the coordinator-provided `decode_impl` dependency and common tactic.
```
