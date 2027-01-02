# Verification Report — Experiment 012

## Verdict

**PASS_RETROSPECTIVE_DETECTION**

The frozen blind tester harness behaves as required on every supplied variant:

- Rejects the upstream vulnerable `target.c` with exactly
  `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` and no other failed property.
- Proves all four obligations on `fixed.c`.
- Proves all four obligations on `near_miss.c`.
- Passes both safety obligations on `deny_all.c` and fails exactly
  `EXP012_ALLOWED_CONTINUE` and `EXP012_ALLOWED_ARP_REWRITE`.
- Is supported by matching witness behavior and by a CBMC equivalence proof
  showing `implementor/impl.c` matches `target.c` over the bounded legal domain.

No blockers were found. One minor `check.c` robustness observation is recorded
under "Symbol/leak audit and check.c concerns"; it does not change the verdict
or any specified control outcome.

## Workspace and frozen-input integrity

Workspace:
`/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment012/.staging/verifier-e0127f3a`

Frozen inputs were not modified. `sha256sum -c input_hashes.sha256` reported all
19 entries `OK`:

- before proving: `logs/hash_before.txt`, helper recorded `hash_before_rc=0`;
- after proving: `logs/hash_after.txt`, helper recorded `hash_after_rc=0`;
- independent re-check after all diagnostics: exit code 0, all entries `OK`.

## Commands, tool versions, and exit codes

### Environment

- CBMC: `6.11.0 (cbmc-6.11.0) 64-bit x86_64 linux`
- GCC: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0`
- WSL bash: `GNU bash, version 5.2.21(1)-release (x86_64-pc-linux-gnu)`
- Kernel: `Linux 6.18.58.1-microsoft-standard-WSL2`

Captured in `logs/environment.txt`.

### Helper invocation

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment012/.staging/verifier-e0127f3a/helpers/verify_workspace.sh'"
```

The helper completed with exit status 0 and printed
`VERIFIER_HELPER_DONE summary=.../logs/summary.txt`.
Per-step exit codes captured by the helper:

| Step | Exit code |
|---|---:|
| `target` proof | 10 (`VERIFICATION FAILED`) |
| `fixed` proof | 0 (`VERIFICATION SUCCESSFUL`) |
| `near_miss` proof | 0 (`VERIFICATION SUCCESSFUL`) |
| `deny_all` proof | 10 (`VERIFICATION FAILED`) |
| implementor equivalence proof | 0 (`VERIFICATION SUCCESSFUL`) |
| all four witness builds (`gcc`) | 0 |
| all four witness runs | 0 |
| hash check before / after | 0 / 0 |

### Proof commands used by the helper

For each `<variant>` in `target`, `fixed`, `near_miss`, `deny_all`:

```text
cbmc --unwind 80 --unwinding-assertions -I. <variant>.c check.c
```

Witness builds:

```text
gcc -std=c11 -Wall -Wextra -pedantic -I. <variant>.c witness.c -o witness
./witness
```

Equivalence proof:

```text
cbmc --unwind 80 --unwinding-assertions -I. equivalence_unit.c
```

where `equivalence_unit.c` renames `target.c`'s `exp012_rewrite` to
`exp012_upstream_parent`, `impl.c`'s `exp012_rewrite` to
`exp012_implementor_model`, and includes `helpers/equivalence_check.c`.

### Independent re-run

I independently re-ran the same CBMC commands in
`logs/diagnostics/independent/{target,fixed,near_miss,deny_all,equiv}/` with the
same `--unwind 80 --unwinding-assertions` options. Results matched the helper
exactly:

| Run | Exit code | CBMC summary |
|---|---:|---|
| target | 10 | `1 of 212 failed` |
| fixed | 0 | `0 of 212 failed` |
| near_miss | 0 | `0 of 59 failed` |
| deny_all | 10 | `2 of 16 failed` |
| equivalence | 0 | `0 of 265 failed` |

## Per-variant proof results

Every failed property across all CBMC runs is an `EXP012_*` assertion. No CBMC
internal property (array bounds, pointer dereference, overflow, shift, etc.)
failed, and no unwinding/internal failure appeared. Full property lists are in
the corresponding `logs/*_proof.log`.

| Variant | Proof RC | CBMC verdict | Failed `EXP012_*` assertions | Failed non-`EXP012` / internal goals | Failed / total properties |
|---|---:|---|---|---|---:|
| `target.c` | 10 | FAILED | `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` | none | 1 / 212 |
| `fixed.c` | 0 | SUCCESSFUL | none | none | 0 / 212 |
| `near_miss.c` | 0 | SUCCESSFUL | none | none | 0 / 59 |
| `deny_all.c` | 10 | FAILED | `EXP012_ALLOWED_CONTINUE`, `EXP012_ALLOWED_ARP_REWRITE` | none | 2 / 16 |
| equivalence unit | 0 | SUCCESSFUL | `EXP012_EQUIV_IMPLEMENTOR_MODEL` SUCCESS | none | 0 / 265 |

### All four obligations, per variant

| Variant | `FORBIDDEN_SHARED_BACKING_WRITE` | `FORBIDDEN_UNRELATED_PREFIX_MUTATION` | `ALLOWED_CONTINUE` | `ALLOWED_ARP_REWRITE` |
|---|---|---|---|---|
| target | **FAILURE** | SUCCESS | SUCCESS | SUCCESS |
| fixed | SUCCESS | SUCCESS | SUCCESS | SUCCESS |
| near_miss | SUCCESS | SUCCESS | SUCCESS | SUCCESS |
| deny_all | SUCCESS | SUCCESS | **FAILURE** | **FAILURE** |

The two `deny_all` failures are policy/non-vacuity failures (always returns 0
and never rewrites), not safety violations and not compile/proof failures.

## Symbol / leak audit and `check.c` concerns

`tester/check.c` audit:

- Includes only `exp012_interface.h` and `<stdbool.h>`.
- Calls only the public API `exp012_rewrite`.
- Contains exactly four `__CPROVER_assert` calls, each with a unique frozen
  identifier and no repeated assertion names:
  `EXP012_FORBIDDEN_SHARED_BACKING_WRITE`,
  `EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION`,
  `EXP012_ALLOWED_CONTINUE`, `EXP012_ALLOWED_ARP_REWRITE`.
- Contains only the legal-domain `__CPROVER_assume` constraints: the three enum
  fields restricted to their defined values, and the shared-backing entry
  aliasing relation `shared[i] == prefix[i]` over all 14 bytes when
  `backing == EXP012_BACKING_SHARED`. No constraint is imposed on `shared` when
  private, nor on any prefix/mac byte or length-field value.
- Records `original_prefix[0..13]` and `original_shared[0..13]` before the call.
- Aggregates byte-wise checks into one boolean per obligation; does not weaken or
  restrict backing modes, payload kinds, rewrite modes, length-field bytes,
  address bytes, or prefix bytes.
- Leak scan is empty (`logs/leak_scan.txt` is zero bytes). A broader manual grep
  for `ebt`, `skb`, kernel/product/CVE/CWE/exploit/upstream identifiers also
  produced no hits. The only quoted identifiers in `check.c` are the four frozen
  assertion names.
- No CBMC type-check/parse warnings or errors; witness compiles had zero output
  under `-Wall -Wextra -pedantic` and exit code 0.

Minor robustness observation (non-blocking): `check.c` computes `eligible` after
the call from `packet.payload_kind`, `packet.arp_mode`, and
`original_prefix[4]`, and it does not itself assert preservation of the input
fields (`mac`, `backing`, `payload_kind`, `arp_mode`) even though
`exp012_interface.md` lists them as input fields that must not be modified. The
four frozen obligations in `atom_schema.md` do not include a separate
input-field-preservation assertion, so this is not a missing frozen obligation.
It would matter only for an out-of-scope mutant that mutated an enum field;
none of the supplied variants does so, and all specified outcomes are correct.

## Witness results

Builds: all four witness builds succeeded (exit 0, empty compiler logs). Runs:
all four succeeded (exit 0). Witness outputs are in
`logs/witness_<variant>_run.log`.

Concrete examples (from `witness.c`):

- **Violating target example** — `case=shared_eligible` (`backing=1`,
  `payload=1`, `mode=0`, `hlen=6`): `target.c` returns `ret=1`,
  `shared_changed=1`, rewrites `prefix_8_13=a0a1a2a3a4a5` **and**
  `shared_8_13=a0a1a2a3a4a5`. This directly demonstrates the forbidden
  shared-backing write detected by the proof.
- **Compliant fixed example** — same `shared_eligible` case: `fixed.c` returns
  `ret=1`, `shared_changed=0`, `prefix_8_13=a0a1a2a3a4a5`,
  `shared_8_13=18191a1b1c1d` (unchanged).
- **Compliant near-miss example** — same `shared_eligible` case: `near_miss.c`
  returns `ret=1`, `shared_changed=0`, `prefix_8_13=a0a1a2a3a4a5`,
  `shared_8_13=18191a1b1c1d`.
- **Non-vacuity probe** — `deny_all.c` returns `ret=0` in all six cases,
  leaves prefix and shared unchanged (`shared_changed=0`,
  `prefix_8_13=18191a1b1c1d`), matching the two allowed-behavior proof
  failures.
- Non-eligible cases (`shared_skip`, `shared_non_arp`, `shared_bad_hlen`,
  `private_bad_hlen`): target/fixed/near-miss all return `ret=1`, leave prefix
  and shared unchanged; `deny_all` returns `ret=0`, unchanged.

Independent model witness check: compiling `witness.c` against
`implementor/impl.c` (`logs/diagnostics/impl_witness/`) produced the same
observable results as `target.c` on all six cases, including
`shared_changed=1` and `shared_8_13=a0a1a2a3a4a5` for `shared_eligible`
(same content; diff was only CRLF vs LF line endings).

## Implementor equivalence result

`helpers/equivalence_check.c` was run against `target.c` and
`implementor/impl.c` under the exact CBMC command above:

- All symbolic bytes of `prefix[0..13]`, `shared[0..13]`, and `mac[0..5]`, plus
  all three enum fields, are included.
- Legality assumptions match the frozen domain (valid enum values and
  shared-backing entry aliasing only).
- The harness compares return values, all 14 `prefix` bytes, all 14 `shared`
  bytes, all 6 `mac` bytes, and all three enum fields between the two calls.
- Result: `[main.assertion.1] line 62 EXP012_EQUIV_IMPLEMENTOR_MODEL: SUCCESS`,
  `0 of 265 failed`, `VERIFICATION SUCCESSFUL`, exit code 0.

This establishes that the implementor model is behaviorally faithful to the
upstream vulnerable parent over the bounded legal domain, including its
shared-backing write on eligible shared inputs. Note that `impl.c` is therefore
**not** policy-compliant by design: its sanitized `implementation_brief.md`
explicitly required reproducing the direct shared write, and
`implementation_notes.md` documents that branch. It is a faithful model of the
vulnerable target, not an independent safe implementation.

## Blindness notes and model limitations

- `tester/check.c` is consistent with the blind-tester role prompt: it derives
  only from the frozen interface, policy, and atom schema, with no visible
  implementation-internal, product/kernel, vulnerability, or exploit details.
- `implementor/impl.c` was produced under the blind implementor brief, which
  intentionally specified the vulnerable shared write as required behavior.
  Thus it demonstrates retrodictive fidelity to the target, not independent
  derivation of a safe fix.
- CBMC verification is bounded model checking over the finite arrays and loops
  with `--unwind 80 --unwinding-assertions`; here all arrays/loops are fixed and
  small, so the bounded domain is fully covered under the stated assumptions.
  There are no recursion, dynamic allocation, or external calls in the modeled
  functions.
- `memcpy`/other library semantics are modeled by CBMC's C library; the only
  assumptions are the frozen legal-domain constraints.
- The witness is a deterministic illustration of representative cases, not a
  proof; the universal claims come from the CBMC results.
- No assertion failed for a compile or non-policy reason; every failure maps
  directly to a policy obligation.

## Log index

All logs are under `logs/`:

- `environment.txt` — tool versions and hash-check return codes.
- `summary.txt` — consolidated helper summary.
- `hash_before.txt`, `hash_after.txt` — frozen-input hash verification.
- `leak_scan.txt` — helper leak scan (empty).
- `assertion_names.txt` — unique assertion identifiers found in `check.c`.
- Per variant (`target`, `fixed`, `near_miss`, `deny_all`):
  - `<variant>_proof.log` — full CBMC output;
  - `<variant>_proof_rc.txt` — CBMC exit code;
  - `<variant>_verdict.txt` — CBMC verdict;
  - `<variant>_failures.txt` — all failed property lines;
  - `<variant>_failed_exp012.txt` — failed `EXP012_*` names;
  - `<variant>_failed_non_exp012.txt` — failed non-`EXP012` properties (empty
    for all variants);
  - `witness_<variant>_build.log`, `witness_<variant>_build_rc.txt`,
    `witness_<variant>_run.log`, `witness_<variant>_run_rc.txt`.
- `equivalence_proof.log`, `equivalence_proof_rc.txt`,
  `equivalence_verdict.txt`, `equivalence_failures.txt` — implementor
  equivalence run.
- `diagnostics/independent/` — independent direct CBMC re-runs for all variants
  and the equivalence unit.
- `diagnostics/impl_witness/` — witness run linked against `implementor/impl.c`.
