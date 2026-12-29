# Experiment 005 — Expanded pilot, 2026-12-28

**Exploratory positive result on one pair after a harness correction.**

## Selection and freeze

Under the [expanded scope](expanded-scope.md) I rejected the [first nomination](expanded-curator.md) because removing the differing assertions leaves identical loops. The [Juliet review](juliet.md) supplied a public-domain matched pair. I checked the pinned fgets source hash and sink blocks. The published goodB2G correction preserves the same input path and ordinary slots 0 through 9. No custom repair was needed.

The [manifest](private/key.txt) records random assignment and hashes. The coordinator retained the untouched source and verified the executed source hashes. The [neutral prompt](blind/spec.txt) described slot behavior without source, security category or labels. The [frozen specification](spec.md) required defined behavior, exact one-hot output and exclusive rejection for all other integers. This covers the documented safety obligation implicitly. The prompt made range-sensitive behavior salient. The agent did not explicitly name array writes before seeing code.

## Locked verdicts and reveal

[Paired verdicts](blind/verdict.md) were saved before scoring against the key. The coordinator knew the labels.

| Label | Published role | Trial 2 proof failures | Goals met | Proof / coverage seconds |
|---|---|---:|---:|---:|
| A | corrected goodB2G | 0/47 | 10/10 | 0.149 / 0.481 |
| B | original bad | 3/47 | 9/10 | 0.081 / 0.062 |

All four assertion sites, normal example 3 and both invalid input classes were reached on both. B missed successful rejection of -1. This is a failed outcome. The [B trace](runs/B/proof.log) establishes a negative array write through CBMC's built-in lower-bound check. Agent assertions A1 and A4 also fail in the model. Contrary to the verifier's wording, C guarantees no particular output after undefined behavior. Count one defect. The [control](runs/A/proof.log) passed. No false positive or missed labeled violation on trial 2. No rates can be inferred.

## Audit and replication

- Fresh Pi CLI sessions used deepseek/deepseek-flash via [ask.ps1](ask.ps1). See blind/ for exact prompts and responses. File and web tools, extensions, context files, skills and session persistence were disabled. The CLI used network for inference without OS-level network or filesystem isolation. The verifier claimed recognition of a CBMC tutorial by the coordinator-created name select_slot. This does not identify Juliet, but training exposure is unresolved. Treat as exploratory.
- The coordinator added two input reachability probes to the generated harness and ran CBMC. [Trial 1](trial1/runs/) was inconclusive. Both proofs failed on a missing body for __CPROVER_cover (A 1/48, B 4/48). Counting this as a defect would falsely flag A. Trial 2 disables coverage calls only in proof mode, keeping all assertions and separate coverage. Specification and source hashes remained fixed. Harness hashes matched across labels. No timeout or unwinding failure occurred.
- In a disposable copy from the repository root run wsl -d Ubuntu -- bash experiment005/run.sh to regenerate trial 2 logs. This overwrites run logs. See [environment](selection.md), per-label .cmd, .time (exit code last), environment.txt and logs. CBMC defaults plus LP64, unwind 12, unwinding assertions in proof mode, separate cover mode, 300 seconds each. The single ten-iteration loop fits the bound. The nondeterministic post-conversion int is unconstrained. Print stubs observe values and normalized error text. Parsing, console failures, actual I/O and other entry points are outside scope.
- Pi MCP curation completed in 79.7 s and 179.5 s (730,760 and 1,588,139 tokens including cache reads, $0.034143 and $0.056291). CLI token counts unavailable. A preliminary Pi help invocation failed after about 3.4 s on a sandbox trust-lock EPERM with no artifact. Approved retry succeeded. All verifier sessions returned artifacts.
