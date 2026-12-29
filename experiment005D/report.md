# Experiment 005D · Authorization · 2026-12-28

**The explicit rule detected a logical error that automatic safety checks missed.** This is a synthetic offline example constructed for this question. It was not drawn from a public vulnerability dataset. No target service, real records or attack script were involved.

## Design

See [protocol](protocol.md). A fresh Pi writer (deepseek/deepseek-flash, write tool only) received a [description of the weakness](writer/prompt.txt) without code or labels. The coordinator froze the [response](writer/spec.md) by SHA-256 before creating the paired implementations. Writer cost was $0.001231 for 5,057 tokens including 3,456 cached, 790 input and 811 output, in 6.4 s. The coordinator knew the intended outcomes and randomly assigned labels.

The signed-in student may read a private grade exactly when the student owns it. C and Rattle compare the same unsigned 8-bit identifiers. Only inconsistent assignments of two classes to one identity are excluded from the policy check. CBMC assumes consistent records. Rattle guards the assertion with the same condition. Neither model implements authentication or storage.

## Findings

| Check | A compares classes | B compares identities |
|---|---|---|
| CBMC default | no property generated | no property generated |
| Rattle totality | proved 46.085 s | proved 2.685 s |
| CBMC with policy | [counterexample](A/policy.log) 0.061 s | [proved](B/policy.log) 0.050 s |
| Rattle with policy | [assertion can panic](logs/apolicy_verify.log) 2.110 s | [proved](logs/bpolicy_verify.log) 3.781 s |

The CBMC witness has requester 4, owner 0, both class 0. Access is granted although 4 differs from 0. Substitution into the [Rattle model](slot/src/apolicy.rt) independently falsifies its unproved panic obligation. Rattle did not generate the witness. The [control](slot/src/bpolicy.rt) implements ownership directly. All four Rattle variants typechecked. Times are single wall measurements, including Bazel overhead for Rattle, excluding typechecking. No speed inference.

Both coverage runs reached owner 7 with access, a distinct classmate, and a denied outsider. The fourth probe asks whether classmate 2 can read owner 7's record. [A](A/cover.log) reaches it and [B](B/cover.log) excludes it as expected. Automatic checks missed one labeled error. The explicit rule produced one true positive and one true negative. The requirement directly suggests the correct predicate. This tests enforcement of a supplied policy, with no evidence about discovery rates or unknown flaws.

## Reproduction

In a disposable workspace copy run wsl -d Ubuntu -- bash experiment005D/run.sh from the repository root. Logs are overwritten. See [CBMC harness](harness.c), [runner](run.sh), [Rattle runner](rattle.sh) and [toolchain](../experiment005B/protocol.md). Inspect each target log because the wrapper can exit zero despite failed obligations. CBMC uses LP64, unwinding assertions and unwind 12 on loop-free logic. Coverage is separate.

[Initial logs](initial/) are unscored. CBMC reported missing body for id on both variants. Renaming the symbolic input function nondet_id resolved it. Rattle rejected carriage returns on all four contract builds. Normalizing line endings to LF resolved that failure. No policy or decision changes.
