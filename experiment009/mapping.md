# Experiment 009 source-to-model mapping

This mapping is coordinator-owned and frozen before role execution. It traces
the selected Flaglang behavior to the neutral finite Rattle interface without
giving challenge identity or source details to the tester.

## Source entities to modeled entities

| Original source entity | Neutral model entity | Meaning |
|---|---|---|
| Country entry with empty `deny` list | target slot 0, 1, or 2 | public target in `XYZ` |
| Flagistan entry with non-empty `deny` list | target slot 3 | protected target in `R \ XYZ` |
| `/switch?to=...` country choice | `source` in `{0,1,2}` | legal guest switch origin; source 3 is password-gated and excluded from `I` |
| `/view?country=...` country choice | `target` in `{0,1,2,3}` | requested target slot |
| signed `iso` cookie | resolved `token: u32` | credential code used by the access check |
| `deny.includes(userISO)` | `target == 3 && token in {7,12,9,15}` | finite restricted-token membership test |
| response grant / message disclosure | `ledger[target] = 1u32`, return `1u32` | observable access effect |
| response denial | no ledger write, return `0u32` | no access effect |

## Token table and YAML typing trace

The coordinator fixes this abstract table for the finite model:

- source slot 0 resolves to token `7` (nominal restricted code for this source);
- source slot 1 resolves to token `0` (the parser-normalized boolean sentinel
  corresponding to the original unquoted `NO` value becoming boolean `false`);
- source slot 2 resolves to token `9` (nominal restricted code for this source).

The protected target slot 3 restricts tokens `{7, 12, 9, 15}`. In the original
source the deny list contains the string codes for these sources, including
the nominal code `12` for the affected source. Because the affected source's
stored value was normalized to a non-string boolean sentinel represented here
as `0`, the membership check `token in {7,12,9,15}` is false and target 3 is
granted for `(source = 1, target = 3)`. This is the exact documented violating
behavior: a legal source-target interaction reaches target 3, outside `XYZ`.

## Frozen policy parameters

- Resource universe `R = {0, 1, 2, 3}` (the four modeled target slots).
- Legal untrusted input domain `I = {(source, target) | source in {0,1,2},
  target in {0,1,2,3}}`, with an arbitrary caller-owned `ledger: [u32; 4]`.
- Allowed set `XYZ = {0, 1, 2}`; forbidden complement `R \ XYZ = {3}`.
- Legal preconditions: `source <= 2`, `target <= 3`, `ledger_in` valid
  4-word `u32` array.
- Observable access channel: the caller-owned ledger array; a grant to target
  `r` sets `ledger[r] = 1u32` and returns `1u32`; a denial leaves the ledger
  unchanged and returns `0u32`.
- Primary confinement encoding: storage/effect confinement, for each
  `r in R \ XYZ`: `ledger_after[r] == ledger_before[r]`.
- Positive-access obligations: for every legal source, `target == 0` implies
  `ret == 1 && ledger_after[0] == 1`, and analogously for targets 1 and 2.

## Target, safe control, near-miss, and deny-all

- **Target (implementor output):** faithfully reproduces the source table and
  membership test, including token `0` for source slot 1. Therefore
  `(source=1, target=3)` grants access and modifies `ledger[3]`.
- **Safe control:** the minimal organizer-rule repair. It normalizes source
  slot 1's token to its nominal code `12`, so the protected target's finite
  membership test catches all legal sources (`7`, `12`, `9`). All public
  target grants for targets 0, 1, 2 are unchanged.
- **Near-miss control:** policy-compliant but exercises allowed variation:
  target 1 grants public targets 0 and 1; target 2 grants public targets 1 and
  2; target 0 grants target 0; target 3 is denied. It never modifies ledger
  index 3, so it tests that the invariant is not over-strong on allowed
  effects.
- **Deny-all probe:** always returns `0u32` and never modifies the ledger. It
  satisfies the safety assertion at index 3 but violates the public positive
  obligations for targets 0, 1, and 2.

## Fidelity notes and limitations

The model is a finite transaction-level abstraction, not a web-service or YAML
parser port. It omits HTTP, cookies, signature details, passwords, and the
full country catalog. It preserves the rule that matters for the trial: a
finite source-to-token normalization table, a finite restricted-token table
for the protected target, and a membership test whose result controls an
observable access grant. The numeric sentinel `0` stands for the parser's
boolean `false` value and is guaranteed distinct from every nominal token code
in the restricted list. The coordinator does not execute the original
challenge or official solver; all evidence is source-level.
