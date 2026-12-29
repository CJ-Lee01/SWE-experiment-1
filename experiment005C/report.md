# 005C · Vulnerability-informed specification · 2026-12-28

**The explicit invariant distinguished this pair. It added no detections over existing safety checks.**

A fresh deepseek/deepseek-flash Pi writer received [this prompt](writer/prompt.txt) with the documented negative-index weakness, domain and normal behavior. Only the write tool was enabled. Neither implementation, solution nor label appeared in the prompt. The writer recognized the weakness class. Its [response](writer/spec.md) was hashed before instrumentation. Writer only: 9.8 s, 7,033 tokens (1,901 input, 1,804 output, 3,328 cache reads), $0.002755. No comparable blind writer usage is available. No claim of token savings.

The coordinator already knew the outcomes. Reused the [Juliet selection](../experiment005/juliet.md), hash-checked 005 C sinks and audited 005B safety translations. No new translation or attack script. This checks a known weakness, not discovery. No additional control repair was required.

## Results

| Mode | A corrected | B original |
|---|---|---|
| CBMC default checks only | pass 0.110 s | lower bound failure 0.052 s |
| CBMC explicit assertion only | pass 0.045 s | counterexample 0.046 s |
| Rattle safety only, prior 005B | proved | unsigned cast obligation false |
| Rattle with assertion | proved 6.549 s | assertion panic obligation false 2.414 s |

[CBMC explicit trace](B/explicit.log) gives -2147483648. The actual signed index is data, not the C output loop's i. B permits this value through data < 10, contradicting the frozen lower bound before the write. [Rattle B](logs/b_verify.log) could not exclude the assertion panic. The same witness independently falsifies its obligation. Rattle did not generate that trace. [Rattle A](logs/a_verify.log) proves the assertion cannot panic. Both Rattle targets typechecked. The assertion changes behavior on the failing path, so the claim concerns the pre-write state. The [uninstrumented check](B/baseline.log) confirms the underlying bad write.

Both [A](A/cover.log) and [B](B/cover.log) reached the slot-zero write and completed with the expected ten integers and no error (2/2 goals each). This guards against rejecting all requests. It does not prove full functional correctness. No false positive or missed labeled defect on this single pair. A stronger next test would use a behavioral rule outside automatic bounds checks.

## Reproduction

From repository root in a disposable copy run wsl -d Ubuntu -- bash experiment005C/run.sh. Existing logs are overwritten. See [runner](run.sh), [harness](harness.c), [Rattle runner](rattle.sh) and [toolchain](../experiment005B/protocol.md). Inspect individual logs instead of relying on wrapper exit status. CBMC 6.11.0 uses unconstrained signed int on LP64, unwind 12 with unwinding assertions for proofs, separate coverage and a 300 s cap per invocation. Only one property was checked in explicit mode. The modeled domain begins after parsing. Output sinks are observers. Rattle retains automatic safety obligations alongside assert!. Bazel verification wall times exclude typechecking and reflect cached dependencies. Timings are single observations.
