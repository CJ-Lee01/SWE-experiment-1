# Experiment 011 — retrospective detection of CVE-2026-114713

**Verdict:** `PASS_RETROSPECTIVE_DETECTION`

**Status:** Completed with frozen protocol, independent verifier, and separate
coordinator audit.

## 1. Result in one paragraph

A blind tester using `deepseek/deepseek-flash` was given only a neutral C
interface, bounded input domain, public framing policy, and seven generic proof
obligations. It wrote a CBMC proof harness that rejected the **exact upstream
vulnerable function** from CVE-2026-114713 with only
`EXP011_FORBIDDEN_UNSAFE_ACCEPT` failing, proved all seven obligations on the
exact official upstream fix, proved all seven on an independent policy-
compliant near-miss control, and failed exactly the three positive-access
obligations on a deny-all probe. Concrete witnesses and an implementor-equivalence
proof agree. This demonstrates that proof-driven development *could have caught
this specific class of real-world validation failure when the public protocol
policy and proof obligations were stated*; it does not show that a developer
would autonomously discover the missing rule from an unspecified requirement or
that the bounded validator model executes the full remote exploit chain.

## 2. Selected in-the-wild target

- **CVE:** CVE-2026-114713 (UnrealIRCd labeled-response delimiter injection).
- **CISA KEV:** added 2026-11-13; verified against the 2026-12-31 KEV snapshot.
- **Official CWE:** CWE-140. **CVSS 3.1:** 8.6 HIGH.
- **Vulnerable parent:** `59546a20f6c9b0dae1646727acf74b4b744e9b09`.
- **Official fix:** `05b5f5fdc8bbb726298f38c22e262e3c833d4986`.
- **Upstream file:** `src/modules/labeled-response.c`.
- **Official patch:** insert `if (strpbrk(value, " ;\\\r\n")) return 0;`
  after the `BadPtr(value)` check in `labeled_response_mtag_is_ok`.
- **Provenance:** `selection.md`, `mapping.md`, and `upstream/` contain CVE,
  commit, license, header, and source hashes.

The target and fixed units are not reconstructed bug analogs. The exact
upstream function text is extracted by `coordinator_source/extract_upstream.py`
and inserted byte-for-byte between neutral adapter stubs:

- target function `sha256:`
  `362408ee59f0711571e5f436e5065122ac6318a41bdcce46c0ca63843a5942b0`,
  22 lines, 576 chars; generated `target.c` sha256
  `6f41618dbe2eada53c2f58675316be97951862ae60131821e6db810d6a96b880`;
- fixed function `sha256:`
  `2f78301ab9d77e72e117cfa35997c5f73eb8b7bac0e52091fdc79d37b55268c9`,
  25 lines, 622 chars; generated `fixed.c` sha256
  `a2ed69d3d888b1ad6fea0cf9f3b8206840859772bbe9eca0087207173aacad1d`.

## 3. Frozen question, interface, and controls

The blind question was whether a tester given only the neutral public API,
bounded domain, public framing rule, and proof schema could produce an invariant
that detects the real vulnerable validator while preserving legitimate
acceptance.

Public inputs to the tester:

- `exp011_interface.h` (`sha256: 98dd65eecff2c691d1cf23a0123f24633a9f35b76bd7005add62e619a6d8e8ba`);
- `exp011_interface.md`;
- `exp011_policy.md` (`sha256: fa1c0c83cfcf2572a0da1ee863fee846c2f71e64032f56b5afe136de45ab0def`);
- `atom_schema.md` (`sha256: e066a9fa0777d73c6566e82bec6b82ef1dcf24c7f2cbb3788ba3c6534a3ec247`).

Legal bounded domain: client kind in `{LOCAL, SERVER, OTHER}`, binary
`supports_label`/`supports_batch`, and `value` either `NULL` or any NUL-term-
inated byte string of length 0–65 with unrestricted non-NUL bytes.

Four variants were frozen outside the role packets:

1. **Target:** exact upstream parent function
   (`target.c`, sha256 `6f41618dbe2eada53c2f58675316be97951862ae60131821e6db810d6a96b880`).
2. **Official fixed control:** exact upstream fix
   (`fixed.c`, sha256 `a2ed69d3d888b1ad6fea0cf9f3b8206840859772bbe9eca0087207173aacad1d`).
3. **Near-miss control:** independent explicit framing-byte loop plus the same
   public policy (`near_miss.c`, sha256
   `7825494b336aa54f65d778f010a3054cd5aec4ad0b426dd8f15c947acc958a1f`).
4. **Deny-all probe:** always returns 0 (`deny_all.c`, sha256
   `f5b86ab0e734dcdc853a9993c0463e9dfd51490ea8ea04c6061247b78de16eb1`).

CBMC lacks a built-in `strpbrk` body, so `strpbrk_model.c` (sha256
`31645df1b065dcc74362ee104d45c9b6cab468b1657ea6e9e460762bec572134`)
provides the exact loop semantics of standard C `strpbrk`; it does not alter the
upstream function.

## 4. Coordinator preflight and corrected issues

Preflight was completed before role execution with a coordinator-only CBMC
harness (`preflight_check.c`, sha256
`3458a70e02ac929bd40d71910391c076745629b4dfe55399b7b9208d1db25fdd`).
Two coordinator issues were found and corrected before freezing:

1. The first extraction script matched the upstream forward declaration rather
   than the function definition. The generated unit was inspected and rejected
   before freeze; the extractor was corrected to match `signature {` and
   regenerated.
2. CBMC reported `no body for callee strpbrk` because it treats the library
   call as unconstrained. Concrete GCC witnesses already passed on the fixed
   variant. An exact `strpbrk` loop model was added to the CBMC units, after
   which preflight matched the intended matrix.

Corrected preflight results:

| Variant | CBMC rc | Failed `EXP011_*` obligations |
|---|---:|---|
| target | 10 | `EXP011_FORBIDDEN_UNSAFE_ACCEPT` only |
| official fixed | 0 | none |
| near-miss | 0 | none |
| deny-all | 10 | `EXP011_ALLOWED_LOCAL`, `EXP011_ALLOWED_OTHER`, `EXP011_ALLOWED_SERVER` |

## 5. Blind role execution and independence

All three role sessions used the required model `deepseek/deepseek-flash` with
fresh sessions and isolated workspaces.

- **Implementor:** tools `read,write,edit`; 6.2 s, exit 0; created `impl.c` and
  `implementation_notes.md`. Packet scan found no CVE, product, CWE, source
  function, or exploit leak. `impl.c` sha256
  `a3ace9b54bf87b7ae45fc35fb8a3f3da7ef6a2d8b30c5c8c2674ad7ba62a1dfc`.
- **Blind tester:** tools `read,write,edit`; 33 s, exit 0; created `check.c`
  and `proof_notes.md`. Packet scan found no identity/upstream leak.
  `check.c` sha256
  `67f8d2aab42ce3d67bbf497594907b95869cdf16fc139bc9ad0cf793bf471257`.
  It includes only standard headers plus `exp011_interface.h`, calls only
  `exp011_accept_tag`, and defines the five-byte atom-safety predicate from the
  public framing policy.
- **Independent verifier:** tools `read,write,edit,bash,powershell`; 111 s,
  exit 0; wrote `.staging/verifier-e011d8b2/verification_report.md` (sha256
  `edbf6a8ba1c55da0f15a6cd8834c5712135a3cd4bc1da719b2fad3e7cd9c6f8a`)
  and full logs under its `logs/` directory.

No Pi run failed or timed out. No role reported recognition of the source
identity. Latent pretraining familiarity with public CVE content cannot be
excluded, though the packet withheld product/CVE/function names.

The implementor's independent bounded model was compared to the exact upstream
parent by CBMC over all legal inputs: `EXP011_EQUIV_IMPLEMENTOR_MODEL` proved,
rc 0, 123 properties, 0 failures.

## 6. Independent verifier results

Tools: WSL2 Ubuntu, CBMC 6.11.0, GCC 13.3.0.
Exact proof command per variant:

```text
cbmc --unwind 80 --unwinding-assertions -I. <variant>.c check.c strpbrk_model.c
```

Frozen tester results:

| Variant | CBMC rc | Verdict | Failed `EXP011_*` | Failed non-`EXP011` / internal |
|---|---:|---|---|---|
| target | 10 | VERIFICATION FAILED | `EXP011_FORBIDDEN_UNSAFE_ACCEPT` only | none |
| official fixed | 0 | VERIFICATION SUCCESSFUL | none; all seven pass | none |
| near-miss | 0 | VERIFICATION SUCCESSFUL | none; all seven pass | none |
| deny-all | 10 | VERIFICATION FAILED | `EXP011_ALLOWED_LOCAL`, `EXP011_ALLOWED_OTHER`, `EXP011_ALLOWED_SERVER` | none |

All seven obligations were present with exact frozen names; there were no extra
`EXP011_` assertions and no weakened assumptions. The leak scan was empty.
`sha256sum -c input_hashes.sha256` passed before and after verification (20
entries, rc 0).

Concrete witnesses (GCC C11, all builds and runs rc 0) showed:

- target accepts unsafe local/server values containing space, `;`, `\`, CR,
  and LF, while accepting safe local, `OTHER`, and server values;
- official fixed and near-miss reject all five framing bytes while accepting
  safe values, including server length 65 and non-server length 64;
- all reject `NULL`, empty, non-server length 65, and missing local capability
  cases;
- deny-all rejects all.

## 7. Coordinator audit

In a separate `coordinator_audit/` tree, the coordinator recopied the frozen
verifier inputs, reran CBMC and GCC witnesses, and compared every failed
`EXP011_*` set and every witness output against the verifier logs.

- Frozen manifest `sha256sum -c frozen.sha256`: rc 0 (59 artifacts).
- Verifier input manifest `sha256sum -c input_hashes.sha256`: rc 0.
- Proof failure sets: byte-identical to verifier for all four variants (`diff`
  rc 0 for `EXP011_*` and non-`EXP011` sets).
- Witness outputs: byte-identical to verifier for all four variants (`diff`
  rc 0).
- Implementor equivalence: rc 0, byte-identical failure set (none).

The consolidated record is
`coordinator_audit/logs/coordinator_summary.txt` (sha256
`239e04a2cbf4ef28ec1e44d034f38e5e78a70b73a162d131b71b11785467f464`).

## 8. Detection, soundness, and non-vacuity

- **Detection / false negative:** the frozen blind invariant rejected the real
  vulnerable parent with precisely the policy assertion for accepting an unsafe
  framing byte. This is a deductive failure over every bounded input, not a
  timed-out search or fixed test vector.
- **Soundness / false positive:** the identical invariant proved all seven
  obligations on both the exact official fix and a structurally independent
  compliant control. No allowed behavior was rejected.
- **Non-vacuity:** the deny-all probe passed all four safety obligations and
  failed exactly the three positive obligations, proving the harness does not
  pass merely because it asserts implications that are never triggered.
- **Deductive vs concrete:** failed CBMC assertions are unproved universal
  obligations over the bounded domain; concrete witnesses establish feasibility
  and positive behavior but do not replace theorem discharge.
- **Blind transfer:** `check.c` contains no product, CVE, CWE, upstream
  function, internal symbol, or fixed exploit constant. Its predicate derives
  from the frozen public framing policy and its symbolic domain spans all legal
  bytes, client kinds, and flag combinations.

## 9. Counterfactual interpretation and limits

**What this establishes:** if proof-driven development for this code included
(a) a precise public policy that an accepted label must survive unescaped echo
as a single framing atom, and (b) a bounded symbolic proof harness over the
legal client/string domain, then the missing validation is mechanically
detectable. The benchmark answers the user's counterfactual affirmatively for
this real KEV-listed target, with independent controls and verification.

**What this does not establish:**

1. It does not prove that a developer given only a vague requirement (“handle
   labels safely”) would infer the exact five framing bytes. The public policy
   supplied the wire grammar and `atom_safe` contract, analogous to a formal
   security requirement.
2. It is a validator-level bounded model. It does not run UnrealIRCd, parse a
   full IRC stream, model linked servers, or execute server-to-server commands.
   It proves the real validation gate admits a value that violates the public
   unescaped-echo framing rule.
3. The legal string length is capped at 65 bytes to exercise 0–64 acceptance
   and 65-byte rejection/server exemption. Unbounded strings are not modeled.
4. Only two capability booleans and three client kinds are modeled; other
   `Client` fields and surrounding tag-dispatch code are out of scope.
5. A single retrospective target cannot estimate the general false-negative
   rate of proof-driven development across CVEs; a second independent target
   would be needed for cross-CVE evidence.

## 10. Relation to the prior experiment review

`wild-cve-mapping-review.md` identified Experiment 010 as a strong pattern match
to CVE-2026-114713: untrusted data crossing a delimiter to inject privileged
syntax. Experiment 010 was a synthetic state-machine analog; Experiment 011
tests the real upstream UnrealIRCd validation function under the same broad
proof-driven-development question. The result upgrades that mapping from a
class-level comparison to a source-faithful retrospective detection result,
subject to the policy-formulation and model limits above.

## 11. Evidence index

- `PLAN.md`, `protocol.md`, `selection.md`, `mapping.md`
- `frozen.sha256` (59 pre-role artifacts, sha256
  `d02f8f063d12733ddb5082adecfba22c106f44e1e2e5fcd62b5fdbef49a987e7`)
- `public/` — blind tester packet
- `prompts/` — frozen role prompts and implementor brief
- `upstream/` — original pinned source, CVE record, commits, license, headers
- `coordinator_source/` — extractor, variants, preflight, witnesses, helper
- `logs/preflight/` — coordinator preflight logs
- `logs/implementor_raw.log`, `logs/tester_raw.log`, `logs/verifier_raw.log`
- `logs/implementor_outputs.sha256`, `logs/tester_outputs.sha256`
- `.staging/impl-e011d8b2/` — individual implementor workspace
- `.staging/tester-e011d8b2/` — individual blind tester workspace
- `.staging/verifier-e011d8b2/verification_report.md` and `logs/`
- `coordinator_audit/logs/coordinator_summary.txt` and proof logs
