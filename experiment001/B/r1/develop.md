# Development

Contracts in `r1/contract.md` were written before the edit.

Change (`Weather/Cache.lean`):
- `needsRefresh` now also returns `true` when `lastError.isSome`, implementing R5 while
  retaining prior freshness, rollback, TTL-boundary and no-data behavior.
- No signature, field, helper or `Weather.Domain` change (R1, R7).

Added `Test.lean` importing `Weather.Cache` with executable scenario tests for fresh
hits, TTL expiry/boundary, TTL 0, clock rollback, forced refresh, failed refresh with
and without last good (preservation of value/times timestamp), retry after failure,
success clearing error, and default back-compat surface.
No formal proofs were added.
