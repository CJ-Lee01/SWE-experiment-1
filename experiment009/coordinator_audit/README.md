# Experiment 009 — coordinator audit

Independent coordinator rerun of the decisive builds in a separate Bazel
package, `/home/chunj/rattle-todo-004/rattle/exp009audit` (distinct from the
verifier package `exp009`).

## Command

From Windows PowerShell (outside the sandbox because the WSL logon session was
unavailable inside it):

```powershell
wsl.exe -e bash --noprofile --norc -lc 'bash /mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009/coordinator_audit/run_coordinator_audit.sh'
```

The script stages the frozen target, tester invariant, safe/near-miss/deny-all
controls, proof/spec files, build template, and witnesses into the
`exp009audit` package; converts sources to LF; and runs:

```text
bazel build --jobs=4 --output_groups=code //exp009audit:catalog_impl //exp009audit:check
bazel build --jobs=4 //exp009audit:check
bazel build --jobs=4 //exp009audit:witness
bazel-bin/exp009audit/witness
```

for each of target, safe, near-miss, and deny-all implementations.

## Result

- Target typecheck rc 0; proof rc 1 with exactly one failed goal:
  `assert!abort-else-EXP009_FORBIDDEN_INDEX_3-allowed`; zero non-`EXP009_` goal
  lines and zero implementation-side error keywords.
- Safe typecheck/proof rc 0; zero failed goals.
- Near-miss typecheck/proof rc 0; zero failed goals.
- Deny-all typecheck rc 0; proof rc 1 with exactly three failed goals:
  `EXP009_ALLOWED_TARGET_0`, `EXP009_ALLOWED_TARGET_1`, and
  `EXP009_ALLOWED_TARGET_2`; no confinement goal failure.
- All four witness build/run steps rc 0.
- `comparison_with_verifier.txt` reports `IDENTICAL` for the verifier and
  coordinator target/deny-all named failed-goal lists and for the full exit-code
  summary.

Key files: `summary.txt`, `target_failed_goals.txt`,
`target_named_goals.txt`, `deny_all_failed_goals.txt`,
`deny_all_named_goals.txt`, `audit_goal_scan.txt`,
`comparison_with_verifier.txt`, `audit_input_hashes.sha256`,
`audit_environment.txt`, `run_coordinator_audit.sh`, and the full
`typecheck_*.log`, `*_proof.log`, and `witness_*.log` files.
