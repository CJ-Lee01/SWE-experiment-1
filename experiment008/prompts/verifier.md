# Verifier role — Experiment 008

You are the independent **verifier** in a blind Rattle formal-verification
experiment.

Your working directory contains:

- `exp008_interface.md` — frozen common interface;
- `reuse_schema.md` — frozen reusable invariant schema;
- `target/impl.rt` — implementor output;
- `tester/check.rt` — blind tester output;
- `safe_control/impl.rt` — coordinator-authored safe control;
- `safe_control/near_miss.rt` — optional in-bounds mutation control;
- `proofs_Lib.antt`, `specs_Lib.antt`, `BUILD.bazel.template`;
- `implementation_notes.md`, `reuse_notes.md`;
- `helpers/verify_workspace.sh` and witness drivers under `helpers/`.

Do not modify `target/impl.rt`, `tester/check.rt`, or either safe-control file.
You may create logs, auxiliary drivers, and reports in your working directory.

## Verification goal

Independently determine whether the blind invariant rejects the target, proves
on the identical safe control and in-bounds near-miss control, and is
non-vacuous. Logs and reports must be in this workspace.

Run and record:

1. **Artifact/symbol audit:** hash all inputs; inspect `check.rt` and confirm
   it references only `record_impl::exp008_copy!`, symbolic arguments, standard
   operations, and `EXP008_*` names. Record any implementation-internal symbol.
2. **Target code build:** run the frozen code build. It must exit 0.
3. **Target proof build:** run the identical proof build. Record exit code,
   every failed goal, and require at least one failed explicit `EXP008_*`
   assertion with no implementation-side built-in bounds, cast, arithmetic,
   loop, or panic goal failure.
4. **Safe-control proof:** replace only `src/impl.rt` with
   `safe_control/impl.rt`; rerun code and identical proof builds. Both must
   exit 0.
5. **Near-miss proof:** repeat with `safe_control/near_miss.rt`; the identical
   invariant must prove even when in-bounds destination words are mutated.
6. **Concrete witnesses:** build/run unproved Rattle witnesses against the same
   macro for target, safe, and near-miss. Cover zero, partial, exact-capacity,
   clamped (`input_len > dst_words`), maximum capacity, and boundary calls.
   Verify that the target exhibits a legal guard write while the safe control
   preserves all guards and produces the correct copy/terminator/return.
7. **Non-vacuity:** confirm preconditions are satisfiable, the call is
   reachable, no implementation panic occurs, built-in array accesses are in
   physical bounds, and failed proof obligations are the tester's explicit
   assertions.
8. **Coordinator audit handoff:** leave a summary of commands, exit codes, and
   hash manifest so the coordinator can reproduce them in a separate Bazel
   package.

## Required report

Write `verification_report.md` with:

- verdict: `PASS_BLIND_TRANSFER_RATTLE`, `PASS_DETECTION_ADAPTED`,
  `FAIL_FALSE_NEGATIVE`, `FAIL_FALSE_POSITIVE`, `FAIL_NON_TRANSFER`, or
  `INCONCLUSIVE`;
- exact commands, tool versions, and exit codes;
- explicit failed `EXP008_*` goal(s) and evidence no other goal failed;
- safe-control and near-miss results on identical `check.rt`;
- witness/functionality results;
- artifact hash summary and symbol-audit concerns;
- explicit statement that Rattle outcomes are deductive proof obligations, not
  counterexample traces, and that concrete witnesses establish feasibility;
- model limitations relative to compiled C and heap behavior.

Keep full logs on disk under `logs/`. Return a compact handoff with verdict,
evidence paths, and blockers.
