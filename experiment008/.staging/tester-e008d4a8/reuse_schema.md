# Experiment 008 — frozen Round 1 reusable invariant schema

This document freezes the reusable guard-invariance schema from Experiment 007R
before any Experiment 008 role execution.

## Parameterized invariant

For a public operation with:

- caller-owned physical storage array `a` of length `N`;
- declared logical destination capacity `d`;
- pre-call snapshot `a0` of `a`;
- operation return value `r`;

the security invariant family is:

1. **Guard preservation:** for every modeled guard position `i` with
   `0 <= i < N`,

   ```text
   i < d || a_after[i] == a0[i]
   ```

2. **Return upper bound:**

   ```text
   r <= d
   ```

The invariant is assumed only under the public legal preconditions for the
interface (for example, bounds on input length and declared capacity). It must
not assume that the input is shorter than the destination, and it must not add
a condition tailored to one implementation's control flow, helper names,
constant-witness values, or exploit path.

## Permitted bounded parameter adaptation

- The physical storage length `N` and maximum declared capacity may be
  instantiated from the new public interface.
- The crate name, macro name, assertion-label prefix, and verification
  function names may be instantiated from the new public interface.
- The logical guard predicate and return-bound predicate must remain the same
  predicate family. Guard positions are written explicitly when Rattle loops
  are unavailable.

## Reuse classification

The tester must classify each part of its invariant:

- **R0 — literal reuse:** the same parameterized invariant module is reused
  unchanged.
- **R1 — schema reuse:** the same predicate family is instantiated with new
  storage/capacity bounds; no bug-specific condition is added.
- **R2 — adapted reuse:** the same security objective requires new structural
  helper logic or additional explicit guard decomposition.
- **R3 — non-transfer:** rejection requires a new exploit-specific condition
  or does not occur.

Record reused assertions, parameter-changed assertions, and any newly written
logic in `reuse_notes.md`.
