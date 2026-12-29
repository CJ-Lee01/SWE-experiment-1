# 005B · Rattle replication · 2026-12-28

**The safety-only check distinguished the variants. The full output contract was inconclusive on the control.** This is a known-outcome replication. No attack script was used. The earlier blind specification and the Juliet documented flaw supply the requirement and ground truth. This does not measure extraction of an invariant from an attack script.

## From witness to rule

For a ten-slot buffer, every attempted write must satisfy 0 ≤ index < 10. Equivalently, for every signed i32 request d, entry to the indexed write implies 0 ≤ d < 10. The valid path must also succeed (for example slot 3), which excludes a reject-all workaround. Do not assume the input is valid.

Take d = -1. B's guard is true. Its C write is below the buffer, and the translated unsigned conversion cannot preserve -1. This falsifies the precise FitsUnsigned goal reported in the [safety log](safety/logs/b_verify.log). This is a manual witness corroborated by the [C bounds failure](../experiment005/runs/B/proof.log), not a Rattle-generated trace. A excludes this entire input class.

## Results

Both translations typechecked. Times are wall seconds for the verification command only.

| Check | A corrected | B original |
|---|---|---|
| Direct CBMC trial 2 | pass 0.149 | bounds counterexample 0.081 |
| Rattle frozen contract | [return goal open](logs/a_verify.log) 131.344 | [cast and return goals open](logs/b_verify.log) 8.969 |
| Rattle safety follow-up | [proved](safety/logs/a_verify.log) 4.467 | [cast goal false](safety/logs/b_verify.log) 2.537 |

The automatic tactic left A's return equality unresolved. Calling every open goal a bug would falsely flag A. The separate follow-up removed only the output postcondition and retained totality and implicit safety checks. It cannot establish correct output or successful service by itself. Bazel times include library work, caching and contention. Typecheck times are separate in logs and safety/logs. No speed or cost ranking is justified.

## Fidelity and reproduction

The [audit](audit.py) passed after explicitly decoding UTF-8. It checks frozen hashes, key syntax, the ten one-hot rows and the follow-up diff. Manual partition review found both implementations initialize zeros and write one for slots 0 through 9, then return the ten entries in original order. Both reject requests ≥10. Negative requests separate them as above. Some models ten emissions and None one error. The representation excludes mixed output by construction. The signed-to-unsigned obligation precedes array access in Rattle. This is a source-level model, not a proof of language equivalence. No execution after C undefined behavior is presumed.

From this directory run python audit.py, then wsl -d Ubuntu -- bash run.sh and wsl -d Ubuntu -- bash safety/run.sh. Use a disposable copy to preserve logs. See [protocol](protocol.md). Inspect individual verify logs because the wrapper prints per-target results but can exit zero on theorem failures.

Pi implementation and initial build timed out at 420 s during standard-library verification. Partial sources, scripts and [initial logs](initial/) survived. Pi reported 1,800,362 tokens including cache reads and $0.060835. Coordinator resumed both builds and ran the separate safety trial. Direct 005 verifier CLI usage was unavailable. Effort is not comparable.
