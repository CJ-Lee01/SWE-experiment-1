# Notes

## QA

- Wrote `Contract.md` before coding, specifying unchanged `resolveFeed` behavior and the new
  `resolveShared` request sequence/commit contract.
- Preserved `resolveFeed` signature and all existing TTL, force, stale-age suppression, and
  failure backoff behavior.
- Added concurrent overlap tests in `Test.lean` using promises/tasks:
  - older slow success loses to newer committed success;
  - older slow failure does not overwrite newer success or metadata;
  - both overlapping fetches run; newer completing first commits and an older finishing later
    cannot overwrite it;
  - newer request commits while older is still pending, and the older later completion is ignored;
  - shared TTL reuse, force bypass, stale fallback, and inclusive backoff deadlines.
- Verified no `sorry`, `axiom`, or `unsafe` in `Weather/Cache.lean` or `Test.lean`.
- Did not modify `Weather/Domain.lean` or build configuration.

## Decisions

- `FeedCache` gained two defaulted bookkeeping fields, `nextRequestSeq` and
  `committedRequestSeq`, so shared-cache ordering state can live inside the supplied
  `IO.Ref (FeedCache α)` without changing the `resolveShared` signature.
- `resolveShared` atomically reads the cache and, when refresh is needed, allocates a strictly
  increasing request sequence via `IO.Ref.modifyGet`, then releases the ref across `fetch`.
  Commit is another atomic `modifyGet` that applies `applyResult` only when the request sequence
  exceeds `committedRequestSeq`.
- `applyResult`'s success branch now updates the existing cache record rather than constructing a
  fresh literal, preserving all bookkeeping fields (and leaving all existing public fields
  unchanged).
- A rejected late request returns `toStateAt nowMs` from the current shared cache.

## Limitations

- No machine-checked proofs were added, per task instructions; correctness is tested by the
  overlap scenarios above.
- Sequence/commit exclusion relies on single `IO.Ref.modifyGet` operations being atomic with
  respect to concurrent requests; fetch work itself is deliberately outside any lock.
- Ordering is by request start sequence, not fetch completion order and not wall-clock timestamp.
- No cancellation, request coalescing/single-flight deduplication, or timeout is implemented;
  overlapping refreshes are explicitly allowed and each commits only if still newest.

## Check results

- `lake build Weather.Cache`: success (exit 0).
- `lake env lean --run Test.lean`: all tests passed, `ALL TESTS PASSED` (exit 0).
