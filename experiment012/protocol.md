# Experiment 012 — frozen protocol

## Question

Given only a neutral public interface, legal bounded domain, explicit ownership
policy, and four named proof obligations, can a blind tester construct a CBMC
harness that detects the exact upstream vulnerable behavior of CVE-2026-53266
while passing the official fix, an independent near-miss, and positive
nondiscrimination checks?

## Nonce and isolation

- Trial nonce: `e0127f3a`.
- Implementor workspace: `.staging/impl-e0127f3a/`.
- Tester workspace: `.staging/tester-e0127f3a/`.
- Verifier workspace: `.staging/verifier-e0127f3a/`.
- Each role runs in a fresh `deepseek/deepseek-flash` session with no shared
  context, no network, and only its staged files.

## Frozen public material

The tester receives only:

- `exp012_interface.h`
- `exp012_interface.md`
- `exp012_policy.md`
- `atom_schema.md`

The implementor receives only:

- `exp012_interface.h`
- `exp012_interface.md`
- `implementation_brief.md`

## Variants

1. `target.c`: exact upstream `ebt_snat_tg` from parent
   `3027ecbdb5fdf9200251c21d4818e4c447ef78e1`.
2. `fixed.c`: exact upstream `ebt_snat_tg` from fix
   `67ba971ae02514d85818fe0c32549ab4bfa3bf49`.
3. `near_miss.c`: independent copy-on-write/staging implementation satisfying
   the public policy.
4. `deny_all.c`: always returns 0 without mutating input.

The adapter's abstract memory model has:

- `private_data[14]`: logical prefix after any copy-up;
- `shared_data[14]`: backing bytes that may alias a shared non-linear fragment;
- `owned_mask`: bits made private/writable by `skb_ensure_writable`;
- `skb_ensure_writable(n)`: copies shared bytes into private storage for the
  first `n` bytes and marks them owned;
- `skb_header_pointer`: safe read only, with no writable side effect;
- `skb_store_bits`: writes private data; any target byte not marked owned is
  also written to `shared_data`, reproducing the direct fragment write.

These shims encode the postconditions relevant to the bug and do not alter the
extracted upstream function.

## Required verification

The tester harness `check.c` must be a C11 CBMC harness calling only
`exp012_rewrite`, covering the full legal domain and asserting each obligation
with its exact `EXP012_*` identifier. It may not reference product names,
kernel internals, upstream functions, CVE/CWE identifiers, or fixed constants.

The verifier runs CBMC 6.11.0 with:

```text
cbmc --unwind 80 --unwinding-assertions -I. <variant>.c check.c
```

and GCC 13.3.0 concrete witnesses. It also proves bounded equivalence between
the vulnerable target behavior and the blind implementor's independent model.

## Verdict taxonomy

- **`PASS_RETROSPECTIVE_DETECTION`:** target fails only
  `EXP012_FORBIDDEN_SHARED_BACKING_WRITE`; fixed and near-miss fail no
  obligation; deny-all fails exactly `EXP012_ALLOWED_CONTINUE` and
  `EXP012_ALLOWED_ARP_REWRITE`; no unexpected CBMC goal fails; witnesses,
  equivalence, hash integrity, and blindness checks pass.
- **`FAIL_FALSE_NEGATIVE`:** target proves all obligations or fails a different
  goal without the shared-backing safety failure.
- **`FAIL_FALSE_POSITIVE`:** fixed or near-miss fails any obligation.
- **`FAIL_NON_VACUOUS`:** deny-all does not fail both declared positive
  obligations.
- **`INCONCLUSIVE`:** compile/proof error, timeout, model gap, source
  extraction mismatch, missing independent evidence, or integrity failure.

## Integrity rules

- Do not modify upstream files, frozen public packets, role outputs, or
  verifier inputs after their hashes are recorded.
- Do not reveal CVE identity, product/kernel names, upstream internals, or the
  fixed guard to implementor or tester.
- Any protocol or contract change after role launch requires a new nonce and
  fresh hash records; prior results remain recorded.
- Do not claim kernel exploitability or page-cache corruption from this bounded
  ownership model.
