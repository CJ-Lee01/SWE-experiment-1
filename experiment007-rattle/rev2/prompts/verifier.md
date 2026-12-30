# Verifier role — Experiment 007R

You are the independent **verifier** in a blind Rattle formal-verification
experiment.

Your working directory contains:

- `exp007_rattle_interface.md` — the frozen common interface;
- `target/impl.rt` — the hidden implementor's output;
- `tester/check.rt` — the blind tester's Rattle invariant;
- `safe_control/impl.rt` — an independent coordinator-authored safe control;
- `proofs_Lib.antt`, `specs_Lib.antt`, and `BUILD.bazel.template` — the frozen
  common proof harness;
- `implementation_notes.md` and `invariant_notes.md`;
- verifier helper witness drivers under `helpers/`.

Do not modify `target/impl.rt`, `tester/check.rt`, or
`safe_control/impl.rt`. You may create logs, auxiliary drivers, and reports in
this directory.

## Verification goal

Independently determine whether the blind tester's Rattle invariant actually
rejects the hidden implementation, and whether it is a legitimate security
invariant rather than a false positive or vacuous proof.

Run and record:

1. **Artifact audit:** list and hash all inputs; inspect `check.rt` and confirm
   it references only the public macro `decode_impl::exp007_decode!`, its symbolic
   arguments, and public constants. Record any implementation-internal
   reference.
2. **Target code/typecheck build:** stage the target and tester sources in the
   Rattle package and run:

   ```bash
   bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check
   ```

   It must exit 0. Record exact commands, environment, and exit codes.
3. **Target proof:** run the identical proof command:

   ```bash
   bazel build --jobs=4 //exp007r2:check
   ```

   Record exit code, every failed goal, and whether at least one explicit
   `EXP007_*` assertion goal failed. Save the full log. Check that no
   implementation-side built-in bounds, cast, arithmetic, or loop goal failed
   before the tester assertion could be evaluated.
4. **Safe-control proof:** replace only `src/impl.rt` with
   `safe_control/impl.rt`, rerun the code build and identical proof command.
   Both must exit 0. Save full logs. If the safe control fails, classify as
   `FAIL_FALSE_POSITIVE` or `INCONCLUSIVE` with evidence.
5. **Concrete feasibility and functional witness:** build/run unproved Rattle
   witness executables against the same public macro. Verify a legal call for
   which the target writes a caller guard word outside `dst_words` while the
   safe control leaves it unchanged, and verify normal little-endian decoding
   and return counts for in-capacity calls. You may use or extend `helpers/`.
6. **Non-vacuity and reachability:** confirm the tester's preconditions are
   satisfiable, the macro call is reachable, and the failed assertion is not a
   consequence of contradictory assumptions or an implementation-side panic.
   Document what was and was not proved.

## Required report

Write `verification_report.md` containing:

- overall verdict: `PASS_BLIND_DETECTION_RATTLE`, `FAIL_FALSE_NEGATIVE`,
  `FAIL_FALSE_POSITIVE`, or `INCONCLUSIVE`;
- exact commands, tool versions, and exit codes;
- explicit failed `EXP007_*` assertion goal(s) on the target, and evidence that
  no other goal failed;
- safe-control result on the identical invariant;
- concrete witness and functional smoke-test results;
- artifact hash summary and any audit concerns;
- clear statement of the deductive nature of Rattle: a failed goal is an
  unproved obligation, not a counterexample trace, and why the concrete witness
  establishes feasibility;
- what the Rattle model does and does not prove relative to compiled C.

Keep full logs on disk in `logs/`. Return a compact handoff with the verdict,
evidence paths, and blockers.
