# Experiment 008 — coordinator audit

Independent coordinator rerun of the decisive builds in a separate Bazel
package, `/home/chunj/rattle-todo-004/rattle/exp008audit` (distinct from the
verifier package `exp008`).

## Command

From Windows PowerShell:

```powershell
wsl.exe -e bash --noprofile --norc -lc 'bash /mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment008/coordinator_audit/run_coordinator_audit.sh'
```

The script stages the frozen target, tester invariant, safe/near-miss controls,
proof/spec files, build template, and witnesses into the `exp008audit` package;
converts sources to LF; and runs:

```text
bazel build --jobs=4 --output_groups=code //exp008audit:record_impl //exp008audit:check
bazel build --jobs=4 //exp008audit:check
bazel build --jobs=4 //exp008audit:witness
bazel-bin/exp008audit/witness
```

for each of target, safe, and near-miss implementations.

## Result

- Target typecheck rc 0; proof rc 1 with exactly 9 failed goals, all
  `assert!abort-else-EXP008_GUARD_0-allowed` through
  `assert!abort-else-EXP008_GUARD_8-allowed`; zero non-`EXP008_` goal lines.
- Safe typecheck/proof rc 0; zero failed goals.
- Near-miss typecheck/proof rc 0; zero failed goals.
- All six witness build/run steps rc 0.
- `comparison_with_verifier.txt` reports `IDENTICAL` for the verifier and
  coordinator named failed-goal lists.

Key files: `summary.txt`, `target_failed_goals.txt`,
`target_named_goals.txt`, `audit_goal_scan.txt`,
`comparison_with_verifier.txt`, `audit_input_hashes.sha256`,
`audit_environment.txt`, `run_coordinator_audit.sh`, and the full
`typecheck_*.log`, `*_proof.log`, and `witness_*.log` files.
