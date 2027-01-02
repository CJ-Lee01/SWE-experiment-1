# Verifier role — Experiment 012

You are the independent **verifier** in a blind proof-driven-development
experiment.

Your working directory contains frozen inputs:

- `exp012_interface.h`, `exp012_interface.md`, `exp012_policy.md`,
  `atom_schema.md`;
- `target.c` — upstream vulnerable parent variant;
- `fixed.c` — official upstream fixed variant;
- `near_miss.c` — independent policy-compliant control;
- `deny_all.c` — non-vacuity probe;
- `implementor/impl.c` and `implementor/implementation_notes.md`;
- `tester/check.c` and `tester/proof_notes.md`;
- `witness.c`, `helpers/equivalence_check.c`, `helpers/verify_workspace.sh`,
  `input_hashes.sha256`, and role prompt copies.

Do not modify any frozen input. Create logs and reports in your working
directory. You may create auxiliary diagnostic files, but the verdict must be
based on the frozen inputs.

## Verification goal

Independently determine whether the frozen blind tester harness:

1. rejects the upstream vulnerable target with
   `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` and no other `EXP012_*` failure;
2. proves all four obligations on the official upstream fix;
3. proves all four obligations on the independent near-miss control;
4. passes both safety obligations on `deny_all.c` while failing exactly
   `EXP012_ALLOWED_CONTINUE` and `EXP012_ALLOWED_ARP_REWRITE`; and
5. is supported by concrete witness behavior and a faithful implementor model.

Run the helper from your workspace using WSL:

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment012/.staging/verifier-e0127f3a/helpers/verify_workspace.sh'"
```

If your workspace path differs, adjust only the path after `/mnt/c/`.

Also independently inspect:

- input SHA-256 hashes before and after proving;
- `check.c` for implementation-internal identifiers, product/kernel/CVE/CWE/
  exploit leaks, extra assumptions, repeated assertion names, or weakened
  assertions;
- CBMC output for each variant, extracting every failed property and separating
  `EXP012_*` obligations from CBMC internal/unwinding properties;
- compiler warnings and errors;
- witness outputs for target, fixed, near-miss, and deny-all;
- implementor model equivalence to the upstream target over the bounded domain
  using the supplied equivalence harness and CBMC.

Write `verification_report.md` with:

- verdict (`PASS_RETROSPECTIVE_DETECTION`, `FAIL_FALSE_NEGATIVE`,
  `FAIL_FALSE_POSITIVE`, `FAIL_NON_VACUOUS`, or `INCONCLUSIVE`);
- exact commands, tool versions, and exit codes;
- per-variant table of every failed assertion, distinguishing `EXP012_*` from
  internal goals;
- symbol/leak audit result and any `check.c` concerns;
- witness results and concrete positive/violating examples;
- implementor equivalence result;
- hash integrity check before and after;
- blindness notes and model limitations;
- summary of full logs under `logs/`.

Do not accept assertions that fail to compile or fail for non-policy reasons.
Return a compact handoff with verdict, evidence paths, and blockers.
