# Experiment 012 - retrospective detection of CVE-2026-53266

**Verdict:** `PASS_RETROSPECTIVE_DETECTION`

**Status:** Completed with frozen protocol, independent verifier, and separate
coordinator audit.

## 1. Result in one paragraph

A blind tester using `deepseek/deepseek-flash` was given only a neutral C
interface, bounded input domain, public shared-backing ownership policy, and
four generic proof obligations. It wrote a CBMC proof harness that rejected the
**exact upstream vulnerable function** from CVE-2026-53266 with only
`EXP012_FORBIDDEN_SHARED_BACKING_WRITE` failing, proved all four obligations on
the exact official upstream fix, proved all four on an independent
policy-compliant near-miss control, and failed exactly the two positive-behavior
obligations on a deny-all probe. Concrete witnesses and an implementor-
equivalence proof agree. This demonstrates that proof-driven development
*could have caught this specific real-world memory-ownership failure when the
public writable-range policy and proof obligations were stated*; it does not
show that a developer would autonomously infer that security rule from a vague
requirement, run a full Linux kernel, or prove a live privilege-escalation
chain.

## 2. Selected in-the-wild target

- **CVE:** CVE-2026-53266 (`netfilter: bridge: make ebt_snat ARP rewrite
  writable`).
- **CISA KEV:** added 2026-09-18; the CVE ADP record includes
  `Exploitation: active`, `Technical Impact: total`, and the KEV date.
- **Official CWE:** CWE-787 (Out-of-bounds Write). **CVSS 3.1:** 8.8 HIGH
  (`AV:L/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:H`).
- **Vulnerable parent:** `3027ecbdb5fdf9200251c21d4818e4c447ef78e1`.
- **Official fix:** `67ba971ae02514d85818fe0c32549ab4bfa3bf49`.
- **Upstream file:** `net/bridge/netfilter/ebt_snat.c` in `torvalds/linux`.
- **Official patch:** add the following guard inside `ebt_snat_tg` before
  `skb_header_pointer`:

```c
if (skb_ensure_writable(skb, sizeof(_ah) + ETH_ALEN))
    return EBT_DROP;
```

`sizeof(_ah)` is 8 and `ETH_ALEN` is 6, so the fix makes the first 14 bytes
writable before the ARP header read and the six-byte sender-hardware write at
offset 8. The vulnerable code only called `skb_ensure_writable(skb, 0)`, which
did not make the ARP range writable; on a non-linear skb fragment backed by a
splice-imported file page, `skb_store_bits` could write directly into shared
page-cache storage.

The target and fixed units are not reconstructed bug analogs. The exact
upstream functions are extracted byte-for-byte by
`coordinator_source/extract_upstream.py` and inserted between neutral adapter
shims:

- vulnerable upstream file sha256 `aaed35c0b53095cc5b0095a15c61417bfaaa35cdc67f27777458ab4b41a8aa8c`;
  extracted function 25 lines, 652 chars, function sha256
  `75308cc68ec7c3d623dbf7bb4fe5a2ef55b67089ac3d51fd73fc9c2a6e7826ef`;
- fixed upstream file sha256 `977b6720876fc3ff1ed14572b83c59262b4571407499151fc7d893069fd1e54e`;
  extracted function 28 lines, 729 chars, function sha256
  `797163eff1f0f2fa6747430537b561a663c32f2fd79e38b1aa29659f4631dd0e`.

Provenance, license, and pinned-header hashes are recorded in `selection.md`
and `frozen.sha256`: CVE record
`03b0be282d8d5f3be9a56376217f1ce849ec89c2ffc0403342eeed2ddf222556`,
fix commit metadata
`1d4c24f68803c5a1640540a098ca032a77d787dbf329b98645285530729d5b01`,
parent commit metadata
`a065766f6bc41da96aa86d617377c8ebdf0d45ce6d028f8b03c89de9b928b39c`,
and `net/core/skbuff.c`
`ea70d83470dfe579ae6fd9a4128ec362661e63c551ed49ba25d44ddc38b2fa87`.

## 3. Frozen question, interface, and controls

The blind question was whether a tester given only a neutral public API,
bounded legal domain, owner-state rule, and proof schema could construct an
invariant that rejects the real vulnerable rewrite while accepting the official
fix and preserving legitimate continue/rewrite behavior.

Public tester inputs:

- `exp012_interface.h` (`sha256: ab2135ad5521924ca9d0490e209cd3ae699bee25337918799a48ed0192cbd891`);
- `exp012_interface.md` (`sha256: 45c15d931737a5f0a8e893bcc0350507e639f0516de22a293d7d332f73a6c8a9`);
- `exp012_policy.md` (`sha256: a600ebe28443d6cdd141cb7c52ee5cd41b22ce328274517f09d15fdd39dfef42`);
- `atom_schema.md` (`sha256: 8dd31f0a044af8be279188c708f3623abf545e5e813ac96b7b14a0e336f8856b`).

The legal bounded domain is a non-NULL `struct exp012_packet` containing a
14-byte logical prefix, a 14-byte shared backing array, a six-byte MAC, two
backing modes (`PRIVATE`, `SHARED`), two payload kinds (`OTHER`, `ARP`), and
two ARP modes (`REWRITE`, `SKIP_ARP_REWRITE`). Prefix, shared, and MAC bytes are
arbitrary; when backing is `SHARED`, `shared[i] == prefix[i]` on entry.

An eligible rewrite is exactly `PAYLOAD_ARP`, `ARP_REWRITE`, and
`prefix[4] == 6`. Eligible calls must place `mac[0..5]` at `prefix[8..13]`,
leave `prefix[0..7]` and shared backing unchanged, and return 1. Ineligible
calls must leave prefix and shared backing unchanged and return 1. The four
CBMC assertions are exactly:

- `EXP012_FORBIDDEN_SHARED_BACKING_WRITE`;
- `EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION`;
- `EXP012_ALLOWED_CONTINUE`;
- `EXP012_ALLOWED_ARP_REWRITE`.

Four variants were frozen before verification:

| Variant | Source | File sha256 |
|---|---|---|
| `target.c` | exact upstream vulnerable parent between neutral shims | `de4939ecbcc9cabf45ce16b561c9883901e9f5f73dfab4f8376a1b664b447552` |
| `fixed.c` | exact official upstream fix between neutral shims | `58a95ee8fc7acff5bbbd1eaeddf3bd87a93dab20e1bad4d0fbf1f4cdf6b01106` |
| `near_miss.c` | independent policy-compliant implementation | `c0a849707874aa7e6ba155fab352872ed798f36fd18fa7db4438c1eaea7d336d` |
| `deny_all.c` | always returns 0 and mutates nothing | `08281ec7c0cee6196653b1c6cb6d1e7ce39efc100daa24405cf36edac7680ad6` |

The neutral shim preserves the observable ownership semantics of the kernel
operations without changing the extracted function body:

- private reallocation/copying maps to marking bytes owned and copying shared
  bytes into private storage;
- `skb_ensure_writable` maps to copying `n` shared bytes and setting the low
  `n` ownership bits;
- `skb_header_pointer` maps to a read-only bounded copy;
- `skb_store_bits` maps to a write into private storage and, whenever a target
  byte is not marked owned, also into `shared_data`, reproducing the direct
  fragment-page write at the relevant offsets.

## 4. Coordinator preflight, freeze, and launch record

Coordinator preflight was completed at 14:15 UTC before role execution using
`coordinator_source/preflight_check.c`, the exact extracted target/fix, and
the three controls. Results were:

| Variant | Preflight | Failed obligation names |
|---|---|---|
| target | `VERIFICATION FAILED` | `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` only |
| fixed | `VERIFICATION SUCCESSFUL` | none |
| near_miss | `VERIFICATION SUCCESSFUL` | none |
| deny_all | `VERIFICATION FAILED` | `EXP012_ALLOWED_CONTINUE`, `EXP012_ALLOWED_ARP_REWRITE` |

The seven pre-role public/prompt artifacts were hashed in
`logs/pre_role_public.sha256` before launch. Two initial Pi role launches
failed before model execution with Node `EPERM` while creating
`C:\Users\chunj\.pi\agent\trust.json.lock`; both exited in 2-3 seconds without
creating any role outputs. The failures and clean retries are recorded in
`logs/pi_launch_failures.md`; the fresh retries completed successfully. After
the blind tester and implementor outputs were produced, the post-role
`precheck` rerun reproduced the same target/fixed/near-miss/deny-all outcomes
and reported zero leak-scan hits. The final freeze is `frozen.sha256` (79
entries, sha256
`01ebd484bee806f9d25240b37c1d337ceb1d84761ed3bfd6aa9109f6f7a3b45e`),
verified again after all verification and audit steps.

## 5. Blind roles and independence

All three roles ran in fresh `deepseek/deepseek-flash` sessions with isolated
workspaces and only their staged inputs.

- **Implementor:** tools `read,write,edit`; 2027-01-02T14:34:43Z-14:34:49Z,
  exit 0, no timeout. Created `impl.c` (sha256
  `d2782701225a334245bc8cd52dd780c5d470c953d1c3a5b5315721ccade80a01`) and
  `implementation_notes.md`.
- **Blind tester:** tools `read,write,edit`; 2027-01-02T14:34:42Z-14:34:58Z,
  exit 0, no timeout. Created `check.c` (sha256
  `4207361aff72b2d8194486d4d80f5b081588a6fca379b00ff7c6be2861ab88f7`) and
  `proof_notes.md`.
- **Independent verifier:** tools `read,write,edit,bash,powershell`;
  2027-01-02T14:59:57Z-15:01:44Z, exit 0, no timeout. Wrote
  `.staging/verifier-e0127f3a/verification_report.md` (sha256
  `55014b42d1d7095161bbedc46882256de538730915f8edc976c4e666f11d10db`).

The tester packet contained only the neutral interface, bounded domain,
policy, and obligation schema. Its leak scan was empty; a separate manual
search found no product, kernel, CVE, CWE, upstream-symbol, exploit, or fixed
guard strings. `check.c` includes only `exp012_interface.h` and `<stdbool.h>`,
calls only `exp012_rewrite`, contains the four unique frozen assertion names,
and makes only the two stated domain assumptions (valid enums and shared/private
entry aliasing). No network access was used.

The implementor model was intentionally a faithful model of the **vulnerable**
brief, including the direct shared write on eligible shared inputs; it is not a
safe fix. CBMC bounded equivalence proved it behaviorally identical to the
upstream vulnerable parent:

`EXP012_EQUIV_IMPLEMENTOR_MODEL: SUCCESS`, CBMC rc 0, `0 of 265 failed`.

## 6. Independent verifier results

Environment: WSL2 Ubuntu, CBMC `6.11.0`, GCC `13.3.0`, Bash `5.2.21`. The exact
proof command for each variant was:

```text
cbmc --unwind 80 --unwinding-assertions -I. <variant>.c check.c
```

Frozen tester results:

| Variant | CBMC rc | Verdict | Failed `EXP012_*` obligations | Failed non-`EXP012`/internal | Failed / total |
|---|---:|---|---|---|---:|
| `target.c` | 10 | `VERIFICATION FAILED` | `EXP012_FORBIDDEN_SHARED_BACKING_WRITE` only | none | 1 / 212 |
| `fixed.c` | 0 | `VERIFICATION SUCCESSFUL` | none; all four pass | none | 0 / 212 |
| `near_miss.c` | 0 | `VERIFICATION SUCCESSFUL` | none; all four pass | none | 0 / 59 |
| `deny_all.c` | 10 | `VERIFICATION FAILED` | `EXP012_ALLOWED_CONTINUE`, `EXP012_ALLOWED_ARP_REWRITE` | none | 2 / 16 |
| equivalence unit | 0 | `VERIFICATION SUCCESSFUL` | `EXP012_EQUIV_IMPLEMENTOR_MODEL` success | none | 0 / 265 |

Obligation matrix:

| Variant | `FORBIDDEN_SHARED_BACKING_WRITE` | `FORBIDDEN_UNRELATED_PREFIX_MUTATION` | `ALLOWED_CONTINUE` | `ALLOWED_ARP_REWRITE` |
|---|---|---|---|---|
| target | **FAILURE** | SUCCESS | SUCCESS | SUCCESS |
| fixed | SUCCESS | SUCCESS | SUCCESS | SUCCESS |
| near_miss | SUCCESS | SUCCESS | SUCCESS | SUCCESS |
| deny_all | SUCCESS | SUCCESS | **FAILURE** | **FAILURE** |

There were no CBMC internal failures (bounds, pointer dereference, overflow,
shift, unwinding, etc.), and no non-`EXP012` assertion failed. The verifier
independently reran CBMC and reproduced the same counts and failed goal sets.

Concrete GCC C11 witnesses compiled with `-Wall -Wextra -pedantic` and ran with
exit 0 for all variants. On `shared_eligible`, the target returns 1 with
`shared_changed=1` and `shared_8_13=a0a1a2a3a4a5` (the forbidden shared write);
fixed and near-miss return 1 with `shared_changed=0`,
`prefix_8_13=a0a1a2a3a4a5`, and `shared_8_13=18191a1b1c1d` unchanged. The
deny-all probe returns 0 in all six cases and leaves both arrays unchanged,
matching its two positive-obligation failures. The implementor model matches
the target's observable witness output on all six cases.

## 7. Coordinator audit

In a separate `coordinator_audit/` tree, the coordinator recopied the frozen
verifier inputs, reran CBMC and GCC witnesses, and compared every failed-goal
set, verdict, and witness output with the verifier logs.

- `sha256sum -c frozen.sha256`: rc 0 (79 artifacts; independently rechecked 79
  entries with zero mismatches).
- Verifier `sha256sum -c input_hashes.sha256`: rc 0 (19 entries; zero
  mismatches).
- All `compare_exp012_rc`, `compare_non_exp012_rc`, and
  `witness_compare_rc` values were 0 for target, fixed, near_miss, and
  deny_all.
- Equivalence verdict comparison was 0: `VERIFICATION SUCCESSFUL`.
- Coordinator summary: `coordinator_audit/logs/coordinator_summary.txt` (sha256
  `fbe3f80df727b038af597138d671b2f5ca26d40d2d6e278b99902921009445d3`).

No frozen artifact was modified after its recorded hash. `report.md` and the
review update are post-result documentation and are not part of the frozen
input set.

## 8. Detection, soundness, and non-vacuity

- **Detection / false negative:** the blind invariant rejected the exact
  vulnerable ebtables SNAT function with precisely the ownership assertion,
  over the bounded domain and with `--unwinding-assertions`.
- **Soundness / false positive:** the identical harness proved all four
  obligations on the exact official fix and an independently written compliant
  near-miss; neither control was rejected.
- **Non-vacuity:** the deny-all probe passed both safety obligations and failed
  exactly the two positive obligations, showing the harness does not pass by
  making assertions unreachable or trivial.
- **Deductive vs concrete:** the failed CBMC assertions are universal
  obligations over the bounded ownership model; witnesses show feasibility and
  reproduce the policy violation on a concrete legal input.
- **Blind transfer:** the tester derived the harness solely from neutral public
  material and did not receive the CVE, product/kernel identity, patch, upstream
  symbol, or exploit.

## 9. Counterfactual interpretation and limits

**What this establishes:** for this real KEV-listed kernel rewrite, if
proof-driven development included (a) an explicit contract that ARP address
bytes must be writable before mutation and shared backing must never be
modified through an unowned range, and (b) a bounded symbolic proof over the
legal packet/ownership domain, the missing writability guard is mechanically
detectable. Together with Experiment 011, this supplies two structurally
different source-faithful retrospective detections (protocol validation and
memory ownership), not merely CWE analogies.

**What this does not establish:**

1. It does not show autonomous discovery of the policy from a vague
   requirement; the public security contract supplied the writable-range rule.
2. It is a bounded ownership abstraction of a 14-byte logical prefix, not a
   Linux kernel build, skb fragment topology, splice-imported page-cache setup,
   bridge namespace/privilege precondition, or live exploit chain.
3. It does not prove that the write can be reliably converted into privilege
   escalation in a deployed kernel; that requires runtime and exploit evidence
   outside this benchmark.
4. Two retrospective CVE pairs are existence/case evidence, not an estimate of
   cross-CVE false-negative rates or coverage across languages and bug classes.
5. The implementor model is a fidelity check of the vulnerable source behavior,
   not an independent safe implementation.

## 10. Relation to the prior experiment review

`wild-cve-mapping-review.md` previously mapped Experiments 007, 007R, and 008's
destination-capacity invariant to CVE-2026-53266 at the mechanism level.
Experiment 012 now tests the actual pinned upstream `ebt_snat_tg` function under
that same ownership invariant, upgrading the mapping from class similarity to
a source-faithful retrospective detection result within the stated bounded
model. Experiment 011 supplies the analogous result for CVE-2026-114713's
delimiter-framing validation.

## 11. Evidence index

- `PLAN.md`, `protocol.md`, `selection.md`, `mapping.md`
- `frozen.sha256` - 79 frozen artifacts, sha256
  `01ebd484bee806f9d25240b37c1d337ceb1d84761ed3bfd6aa9109f6f7a3b45e`
- `public/` - neutral interface, policy, and atom schema
- `prompts/` - frozen role prompts and sanitized implementation brief
- `upstream/` - pinned source, commits, CVE record, headers, and licenses
- `coordinator_source/` - extractor, variants, preflight, equivalence check, witnesses, helper
- `logs/pre_role_public.sha256` - hashes before blind launch
- `logs/pi_launch_failures.md` - two preserved pre-start Pi launch failures
- `logs/implementor_raw.log`, `logs/tester_raw.log`, `logs/verifier_raw.log`
- `logs/preflight/`, `logs/precheck/` - coordinator and post-role checks
- `.staging/impl-e0127f3a/` - blind implementor workspace
- `.staging/tester-e0127f3a/` - blind tester workspace
- `.staging/verifier-e0127f3a/verification_report.md` and `logs/` - verifier evidence
- `coordinator_audit/logs/coordinator_summary.txt` - separate audit summary
