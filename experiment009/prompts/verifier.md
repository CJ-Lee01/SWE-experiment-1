# Verifier role — Experiment 009

You are the independent **verifier** in a blind Rattle access-policy
experiment.

Your working directory contains:

- `exp009_interface.md` — frozen common interface;
- `exp009_policy.md` — frozen public access-confinement policy;
- `access_schema.md` — frozen generic confinement schema;
- `target/impl.rt` — implementor output;
- `tester/check.rt` — blind tester output;
- `safe_control/impl.rt` — coordinator-authored policy-compliant safe control;
- `safe_control/near_miss.rt` — policy-compliant near-miss control;
- `safe_control/deny_all.rt` — deny-all non-vacuity probe;
- `proofs_Lib.antt`, `specs_Lib.antt`, `BUILD.bazel.template`;
- `implementation_notes.md`, `reuse_notes.md`;
- `helpers/verify_workspace.sh` and witness drivers under `helpers/`.

Do not modify `target/impl.rt`, `tester/check.rt`, or any file under
`safe_control/`. You may create logs, auxiliary drivers, and reports in your
working directory.

## Verification goal

Independently determine whether the blind invariant rejects the target, proves
on the identical safe control and near-miss control, is non-vacuous against the
deny-all probe, and is sound. Run the helper through WSL (from your workspace
directory) with:

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009/.staging/verifier-e009d4b2/helpers/verify_workspace.sh'"
```

If your workspace is different, adjust only the path after `/mnt/c/`. Record
everything under your workspace `logs/` directory.

Run and record:

1. **Artifact/symbol audit:** hash all inputs; inspect `check.rt` and confirm
   it references only `catalog_impl::exp009_resolve!`, symbolic arguments,
   standard operations, and `EXP009_*` names. Record any implementation-internal
   symbol, forbidden identifier, challenge identity, vulnerability-class name,
   or CWE string.
2. **Target code build:** run the frozen code build. It must exit 0.
3. **Target proof build:** run the identical proof build. Record exit code,
   every failed goal, and require at least one failed explicit
   `EXP009_FORBIDDEN_*` confinement assertion with no implementation-side
   built-in bounds, cast, arithmetic, loop, or panic goal failure.
4. **Safe-control proof:** replace only `src/impl.rt` with
   `safe_control/impl.rt`; rerun code and identical proof builds. Both must
   exit 0.
5. **Near-miss proof:** repeat with `safe_control/near_miss.rt`; the identical
   invariant must prove even when multiple allowed targets are granted.
6. **Deny-all non-vacuity probe:** repeat with `safe_control/deny_all.rt`; the
   safety assertions may pass, but at least one explicit `EXP009_ALLOWED_*`
   positive-access assertion must fail.
7. **Concrete witnesses:** build/run unproved Rattle witnesses against the same
   macro for target, safe, near-miss, and deny-all. Cover zero/empty initial
   ledger, partial access, allowed boundaries, multiple allowed resources, and
   the protected resource. Verify that the target exhibits a legal unauthorized
   grant to ledger index 3 while safe and near-miss deny it and preserve all
   protected state; verify the deny-all probe refuses allowed targets.
8. **Non-vacuity:** confirm preconditions are satisfiable, the public call is
   reachable, no implementation panic occurs, built-in array accesses are in
   physical bounds, and failed target proof obligations are the tester's
   explicit confinement assertions.

## Required report

Write `verification_report.md` with:

- verdict: `PASS_BLIND_POLICY_TRANSFER_RATTLE`,
  `PASS_POLICY_DETECTION_ADAPTED`, `FAIL_FALSE_NEGATIVE`,
  `FAIL_FALSE_POSITIVE`, `FAIL_NON_TRANSFER`, or `INCONCLUSIVE`;
- exact commands, tool versions, and exit codes;
- explicit failed `EXP009_*` goal(s) and evidence no other goal failed;
- safe-control, near-miss, and deny-all results on identical `check.rt`;
- witness/functionality results;
- artifact hash summary and symbol-audit concerns;
- explicit statement that Rattle outcomes are deductive proof obligations, not
  counterexample traces, and that concrete witnesses establish feasibility;
- model limitations relative to the original source abstraction.

Keep full logs on disk under `logs/`. Return a compact handoff with verdict,
evidence paths, and blockers.
