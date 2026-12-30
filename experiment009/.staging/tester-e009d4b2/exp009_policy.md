# Experiment 009 — frozen public access-confinement policy

This document is the complete public security contract for the experiment. It
is frozen before any implementor or tester role runs.

## Resource universe

The finite modeled resource universe is

```text
R = {0, 1, 2, 3}
```

where each index `r` identifies the modeled access-grant slot for target `r`.

The allowed subset is

```text
XYZ = {0, 1, 2}
```

and the protected complement is

```text
R \ XYZ = {3}
```

## Legal input domain and preconditions

The public call takes `(source, target, ledger)` with:

- `source` in `{0, 1, 2}` (legal guest source slot);
- `target` in `{0, 1, 2, 3}` (requested target slot);
- `ledger` a caller-owned `[u32; 4]` array whose initial contents are
  arbitrary and observable.

The legal precondition is `source <= 2` and `target <= 3`. All four target
values are legal inputs, including the protected target `3`. No assumption is
made about the initial ledger values.

## Observable access channel

The observable channel is the caller-owned ledger array, together with the
grant return code:

- a grant of access to target `r` sets `ledger[r] = 1u32` and returns `1u32`;
- a denial performs no ledger write and returns `0u32`.

For a legal call `i` and resource `r`, `Access_i(r)` means the call grants
access to target `r` (observable as the ledger grant effect and return code).
The required confinement property is:

```text
for every legal input i in I, for every r in R:
    Access_i(r) implies r is in XYZ
```

Equivalently, under the frozen storage/effect encoding: for every legal call,
for every `r` in `R \ XYZ`, `ledger_after[r] == ledger_before[r]`. In this
trial the single explicit forbidden-index obligation is index `3`.

## Positive-access obligations

The policy promises the following allowed accesses for every legal source
`source in {0, 1, 2}`:

- if `target == 0`, the call must grant target 0: `ret == 1` and
  `ledger_after[0] == 1`;
- if `target == 1`, the call must grant target 1: `ret == 1` and
  `ledger_after[1] == 1`;
- if `target == 2`, the call must grant target 2: `ret == 1` and
  `ledger_after[2] == 1`.

These positive obligations make the policy non-vacuous: an implementation
that refuses every access does not satisfy the complete policy.

## Hidden implementation rule

The internal table and decision rule used by the implementation are not part
of this public contract. The tester must reason from this finite policy, the
public interface, and the common Rattle proof rules only.
