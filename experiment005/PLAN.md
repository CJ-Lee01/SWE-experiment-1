# Experiment 005 — Blind formal verification pilot

**Status** Planned only. No challenge has been qualified, downloaded or scored.
This plan is for the coordinator. Keep it out of the verifier's context.

## Question

Can an agent derive a meaningful safety property from a small educational
program's intended behavior, then use a formal checker to distinguish the
original from an independently justified safe reference?

Score two things separately. Did the proposed property express the relevant
requirement? Did the checker establish the right result for that property?
A challenge solution may demonstrate an intended puzzle solution without
documenting any violated requirement.

## First session

Aim for one qualified, self-contained, offline toy program in C and one
matched safe control. Use CBMC directly on C to avoid translation drift.
Keep the Rattle and Lean experiments unchanged. Defer cross-language
comparisons until the C baseline is reproducible.

1. **Check tooling.** From PowerShell run
   `wsl -d Ubuntu -- bash -c '~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc --version'`.
   Experiment 004 used CBMC 6.11.0. Record the actual version, platform
   and C data model. No Rattle rebuild is needed.
2. **Qualify before testing.** An independent curator reviews the public
   source, terms, problem statement and organizer solution. Require a
   clear behavioral rule, a documented discrepancy with that rule, and
   a reference implementation or separately reviewed correction that
   preserves legitimate behavior. Record the evidence and source revisions.
   Exclude live services, realistic targets, cryptographic challenges,
   binary-only tasks, and puzzles whose intended success is valid behavior.
   Use source as data. Do not execute supplied binaries or solution scripts.
3. **Freeze the protocol.** Codex owns qualification and scoring. Save a
   dated manifest of source hashes, provenance, eligibility, expected
   behavior, control justification and randomized labels. Keep this and
   all solution material outside the verifier's accessible workspace.
   Preserve an untouched copy of each source. Document any redactions.
4. **Freeze the specification first.** Give a fresh verifier only the
   neutral behavior description, interface and input domain. Ask for
   properties with explicit preconditions, permitted outcomes and at least
   one normal case that must succeed. Freeze the property text and hash
   before exposing either implementation. Do not suppress invalid inputs
   merely because they are inconvenient to model.
5. **Run the same check twice.** Use opaque labels A and B. Give the
   verifier only the blinded sources and frozen specification. Use the
   same harness, bounds, compiler assumptions and resource limits for both.
   Save commands, tool versions, logs, elapsed time, assertions and coverage.
   Use unwinding assertions. Check that normal behavior and each relevant
   assertion are reachable. Record any stubs and excluded code. Set a
   provisional 10-minute limit per variant. Score timeouts as inconclusive.
6. **Lock then reveal.** Save both verdicts and a short rationale before
   revealing labels or solution material. Independently compare the frozen
   properties with the documented rule. Check whether any failed assertion
   actually concerns that rule. Record later revisions as separate trials.

## Coordinator-only shortlist

The previous session checked repository listings only. These are candidate
files, not established examples of security defects. The source sizes below
refer to individual files. Verify licensing before reuse or distribution.

- [DownUnderCTF 2024 archive](https://github.com/DownUnderCTF/Challenges_2024_Public/tree/f2797a33d8f5851508f37e854afceedf85eee8a3).
  Inspect Number Mashing first (491 B C source), then Dungeon (5,811 B C
  source). Each directory includes a Python solution. Both are reverse
  engineering puzzles and may fail the behavioral-rule criterion.
- [SekaiCTF 2023 archive](https://github.com/project-sekai-ctf/sekaictf-2023/tree/4dc0f1fb2836c64b3a502e2538ba32530996b8c9).
  Play for Free has Rust source and a Python solution. Defer it to a
  separate Rust feasibility study.

If neither C candidate qualifies, record the exclusions and stop with a
selection report. Do not manufacture a defect or count a solved puzzle as
a detected vulnerability. A different benchmark needs its own stated scope.

## Isolation and handoff

Use fresh Pi contexts (deepseek/deepseek-flash) for bounded independent
work under the workspace instructions. The coordinator must check actual
file access and inputs. A new chat alone does not isolate the holdout.
Disable network and restrict the verifier to the blinded bundle. If that
cannot be enforced, label the run exploratory. Public tasks may also be
present in model training data. Record recognition or other leakage.
Do not use experimental SDD.

## Results to retain

- `selection.md` with eligibility evidence or exclusions.
- `spec.md` and a frozen manifest with hashes and assumptions.
- `runs/A/` and `runs/B/` with commands, harness, environment, logs,
  reachability checks and verdicts. Keep the label key separate until reveal.
- `report.md` with requirement alignment, paired results, limitations,
  timing and available agent usage. Report failed runs and retries separately.

| Observation | Interpretation |
|---|---|
| Original violates the relevant property and the control passes | Positive pilot result if the evidence and coverage checks hold |
| Both pass | Check for a missed requirement, insufficient model or invalid ground truth |
| Both fail | Review the specification, control and harness independently |
| Only the control fails | Recheck labels, control behavior and assumptions |
| Timeout, incomplete unwinding, unreachable assertion or unresolved model gap | Inconclusive |

A single pair establishes feasibility at most. Report the checked scope
and assumptions. Do not infer detection rates or general security from it.

## Prompt for the next session

Read experiment005/PLAN.md as coordinator. Begin with the tooling and
qualification gates. Keep the solution and candidate names out of the
verifier's context. Complete one blinded pair if eligible, otherwise
document the selection outcome. Preserve experiment003 and experiment004.
