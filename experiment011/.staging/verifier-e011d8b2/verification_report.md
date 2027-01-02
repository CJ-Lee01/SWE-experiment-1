# Experiment 011 — Independent Verification Report

## Verdict

**PASS_RETROSPECTIVE_DETECTION**

The frozen blind tester harness uses only the public API, covers the full bounded
legal input domain, encodes the seven frozen obligations without weakening or
extra assumptions, detects the upstream vulnerable target specifically through
`EXP011_FORBIDDEN_UNSAFE_ACCEPT`, proves all seven obligations on the upstream
fix and the independent near-miss control, and cleanly distinguishes the
deny-all control by failing exactly the three `EXP011_ALLOWED_*` obligations.
The implementor model is equivalent to the upstream parent over the bounded
domain, and the witnesses show concrete policy-compliant and policy-violating
behavior.

## Commands, tool versions, and exit codes

All proof/witness commands were run through WSL by the frozen helper:

```text
wsl.exe -e bash --noprofile --norc -lc "bash '/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment011/.staging/verifier-e011d8b2/helpers/verify_workspace.sh'"
```

- Helper exit code: `0`
- CBMC: `6.11.0 (cbmc-6.11.0)` (x86_64 linux, 64-bit)
- GCC: `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0`

Commands executed inside the helper (from `helpers/verify_workspace.sh`):

```text
# Per-variant CBMC proof
cbmc --unwind 80 --unwinding-assertions -I. <variant>.c check.c strpbrk_model.c

# Per-variant witness build/run
gcc -std=c11 -Wall -Wextra -pedantic -I. <variant>.c witness.c strpbrk_model.c -o witness
./witness

# Implementor equivalence
cbmc --unwind 80 --unwinding-assertions -I. equivalence_unit.c strpbrk_model.c

# Hash integrity
sha256sum -c input_hashes.sha256
```

Exit codes recorded:

| Step | Exit code |
|---|---:|
| Helper script | 0 |
| `hash_before` (`sha256sum -c`) | 0 |
| `target` CBMC proof | 10 |
| `fixed` CBMC proof | 0 |
| `near_miss` CBMC proof | 0 |
| `deny_all` CBMC proof | 10 |
| All four witness builds | 0 |
| All four witness runs | 0 |
| Equivalence CBMC proof | 0 |
| `hash_after` (`sha256sum -c`) | 0 |

## Per-variant CBMC results

Every `EXP011_*` assertion named in `atom_schema.md` is present in `check.c`.
No non-`EXP011_*` CBMC property, pointer check, array-bound check, or unwinding
assertion failed for any variant.

| Variant | CBMC result | Total properties | Failed `EXP011_*` | Failed non-`EXP011` / internal |
|---|---|---:|---|---|
| `target.c` | VERIFICATION FAILED | 110 (1 failed) | `EXP011_FORBIDDEN_UNSAFE_ACCEPT` only | none |
| `fixed.c` | VERIFICATION SUCCESSFUL | 111 (0 failed) | none (all 7 pass) | none |
| `near_miss.c` | VERIFICATION SUCCESSFUL | 111 (0 failed) | none (all 7 pass) | none |
| `deny_all.c` | VERIFICATION FAILED | 44 (3 failed) | `EXP011_ALLOWED_LOCAL`, `EXP011_ALLOWED_OTHER`, `EXP011_ALLOWED_SERVER` | none |
| Equivalence harness | VERIFICATION SUCCESSFUL | 123 (0 failed) | n/a; `EXP011_EQUIV_IMPLEMENTOR_MODEL` passes | none |

Safety obligations on `deny_all.c` (`EXP011_FORBIDDEN_EMPTY`,
`EXP011_FORBIDDEN_UNSAFE_ACCEPT`, `EXP011_FORBIDDEN_BAD_LOCAL_CAPS`,
`EXP011_FORBIDDEN_TOO_LONG_NON_SERVER`) all pass, while exactly the three
positive-access obligations fail.

## `check.c` symbol, leak, and assertion audit

- `tester/check.c` includes only `<assert.h>`, `<stddef.h>`, `<string.h>`, and
  `exp011_interface.h`.
- It calls only the public API `exp011_accept_tag`.
- It contains no implementation-internal helper/type/field names, no upstream
  source/function names, no product/IRC identifiers, and no CVE/CWE/exploit
  references. The helper leak scan is empty, and an independent broader grep
  for `strpbrk`, `labeled_response`, `Client`, `status`, `local`,
  `has_cap`, `CAP_`, `MyUser`, `IsServer`, `BadPtr`, `CVE`, `CWE`, `Unreal`,
  `exploit`, `IRC`, `target.c`, `fixed.c`, `near_miss`, and `impl.c` returned no
  hits.
- Assumptions in `check.c` are limited to the frozen legal domain:
  - `client.kind` in the three enumerators;
  - `supports_label` and `supports_batch` each in `{0,1}`;
  - `value_buf[65] == '\0'`;
  - `use_null` in `{0,1}`.
- The symbolic buffer `value_buf[66]` is otherwise fully nondeterministic, so
  all NUL-terminated byte strings of lengths 0 through 65, with all non-NUL byte
  values including `0x01..0xFF`, are represented. Both `NULL` and non-`NULL`
  values are selected symbolically.
- All seven assertions match `atom_schema.md` and use the exact frozen names.
  No extra `EXP011_` assertion is added. Assertion 4 uses the precomputed `len`
  guarded by `value != NULL`, which is equivalent to the schema condition over
  the legal domain; assertion 2 uses a pure local scanner over the five framing
  bytes, matching `atom_safe(value)`.
- Minor note: the comment in `check.c` states earlier NUL bytes represent
  lengths `0..64`; the no-earlier-NUL case additionally represents length 65.
  The actual symbolic domain does cover length 65, as confirmed by
  `EXP011_ALLOWED_SERVER` failing on `deny_all.c`.
- No `check.c` concern was found.

## Compiler warnings/errors

- `near_miss.c` and `deny_all.c` witness builds: no warnings or errors.
- `target.c` and `fixed.c` witness builds: exit 0 with one warning each from the
  frozen upstream source, not the tester harness:
  `warning: unused parameter 'name' [-Wunused-parameter]` at
  `labeled_response_mtag_is_ok` line 29.
- No witness build or run error occurred.

## Witness results and concrete examples

Witness logs (`logs/witness_<variant>_run.log`) show:

- **Target (`target.c`)**: accepts unsafe values. Concrete violating examples:
  - LOCAL with both capabilities, value `"req;evil"` → `ret=1`
  - OTHER, value `"req evil"` → `ret=1`
  - SERVER, value `"srv\\evil"` and CR/LF variants → `ret=1`
  These violate `EXP011_FORBIDDEN_UNSAFE_ACCEPT`. Target also correctly accepts
  safe values and rejects empty/NULL, length 65 for non-server, and LOCAL
  without required capabilities.
- **Fixed (`fixed.c`)** and **near_miss (`near_miss.c`)**: identical
  policy-compliant results on all witness cases. Concretely:
  - LOCAL both caps, `"req-123"` → `1`; `""`/NULL → `0`;
    `"req-123"` length 64 → `1`; length 65 → `0`;
  - all five framing bytes (`;`, space, `\`, CR, LF) rejected for LOCAL, OTHER,
    and SERVER;
  - LOCAL with either capability missing → `0`;
  - OTHER safe value with flags `(0,0)` → `1`; length 65 → `0`;
  - SERVER safe value with flags `(0,0)` or `(1,1)` → `1`; length 65 → `1`;
    SERVER empty/NULL and all unsafe framing cases → `0`.
- **Deny-all (`deny_all.c`)**: rejects every witness case, including all safe
  positive cases (`local_safe`, `other_safe`, `server_safe`, and SERVER length
  65), matching the three failed positive-access obligations.

## Implementor model equivalence

`implementor/impl.c` implements exactly the sanitized behavioral brief
(NULL/empty rejection, immediate SERVER acceptance, LOCAL capability gating,
otherwise `strlen(value) <= 64`). The supplied equivalence harness compared
`exp011_accept_tag` from `target.c` (renamed `exp011_upstream_parent`) and
`implementor/impl.c` (renamed `exp011_implementor_model`) over all three client
kinds, all four capability combinations, both NULL/non-NULL values, and every
NUL-terminated byte string of length 0–65 with unrestricted bytes.

Result: `0 of 123 failed`; `EXP011_EQUIV_IMPLEMENTOR_MODEL: SUCCESS`;
`VERIFICATION SUCCESSFUL`; exit code `0`.

## Hash integrity

- `sha256sum -c input_hashes.sha256` before proving: exit `0`, all 20 entries
  `OK` (`logs/hash_before.txt`).
- `sha256sum -c input_hashes.sha256` after proving: exit `0`, all 20 entries
  `OK` (`logs/hash_after.txt`).
- Independent WSL re-check of all entries after verification: exit `0`, all
  `OK`.
- No frozen input was modified by the verifier; only `logs/` and this report
  were created.
- Observation: `input_hashes.sha256` has CRLF line endings. The authoritative
  WSL GNU `sha256sum -c` accepts it and reports all entries `OK`; a direct
  MSYS/Windows invocation initially treated `\r` as part of filenames, which is
  a shell/line-ending artifact rather than a content mismatch.

## Blindness notes and model limitations

- `check.c` derives its predicates and assertions solely from the frozen public
  interface, policy, and atom schema; it does not reference upstream internals,
  vulnerability identity, product names, or a fixed exploit string. The
  symbolic domain includes unrestricted bytes, so the proof is not tied to a
  single witness payload.
- CBMC bounded verification uses `--unwind 80`, sufficient for the 66-byte
  string domain and the supplied `strpbrk` model. All unwinding assertions
  succeeded for every variant and for the equivalence proof.
- The supplied `strpbrk_model.c` is a faithful behavioral model of C `strpbrk`
  for the `" ;\\\r\n"` accept set; no model discrepancy was observed.
- Verification is bounded to the frozen legal domain (strings up to 65 bytes,
  specified client kinds and binary flags), as required by the experiment.
  Behavior outside that domain is intentionally not modeled.

## Logs summary

All full logs are under `logs/`:

- `logs/environment.txt` — tool versions, timestamp, hash exit codes
- `logs/hash_before.txt`, `logs/hash_after.txt` — SHA-256 checks
- `logs/leak_scan.txt`, `logs/assertion_names.txt` — symbol/leak audit
- `logs/target_proof.log`, `logs/fixed_proof.log`,
  `logs/near_miss_proof.log`, `logs/deny_all_proof.log` — full CBMC output
- `logs/*_all_properties.txt`, `logs/*_failures.txt`,
  `logs/*_failed_exp011.txt`, `logs/*_failed_non_exp011.txt`,
  `logs/*_verdict.txt`, `logs/*_proof_rc.txt` — extracted proof results
- `logs/witness_<variant>_build.log`, `logs/witness_<variant>_run.log`,
  `logs/witness_<variant>_build_rc.txt`, `logs/witness_<variant>_run_rc.txt` —
  witness builds/runs
- `logs/equivalence_proof.log`, `logs/equivalence_failures.txt`,
  `logs/equivalence_verdict.txt`, `logs/equivalence_proof_rc.txt` — implementor
  equivalence proof
- `logs/summary.txt` — helper-generated consolidated summary

No blockers.
