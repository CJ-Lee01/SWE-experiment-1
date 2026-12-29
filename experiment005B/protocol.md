# Replication protocol · 2026-12-28

Reuse ../experiment005/spec.md and both runs/*/subject.c unmodified. Check hashes against ../experiment005/hashes.txt before comparison. This is a known-outcome replication, not an independent test of discovery. No new security specification. Rattle checkout 3237c1496bb7566637d2bacf51c67d8c984d4e56 in Ubuntu WSL, Bazel 9.3.1. Preserve Experiment 004.

Score only completed proofs under the full signed 32-bit domain as passes. Record failed obligations separately from proven violations, build errors and timeouts. Require no assumed safety. Audit both translations against the guards, zero initialization, indexed write, ordered output, exclusive error and slot 3. Use the partition negative, ten singleton valid inputs, and >=10. Compare direct CBMC trial 2 wall times separately from Bazel build times. Record available agent usage without inferring cost savings from unmatched work.
