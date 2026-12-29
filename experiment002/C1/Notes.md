# Notes

## QA
- `Weather/Cache.lean`: added `resolveShared` and sequence fields (`nextRequestId`, `committedRequestId`) with defaults; `applyResult` now preserves sequencing fields on success while keeping all original cache semantics.
- `resolveFeed` signature and public behavior unchanged; TTL, force refresh, stale suppression (>= 60000ms), and failure backoff all reuse the existing helpers.
- Added 9 proved universal theorems in `FeedCache` namespace covering backoff positivity/cap, success/error result fields, stale suppression non-occurrence after success, fresh TTL behavior after success, backoff after error, exact stale-suppression characterization, and suppressed-state output.
- Extended `Test.lean` with concurrent overlap tests using promise gates: late older success cannot overwrite newer success, late older error cannot overwrite newer success or install backoff state, overlapping older commits first then newer overwrites, plus shared TTL hit and force refresh.

## Decisions
- Request order is the order in which refreshes reserve an id under atomic `IO.Ref.modifyGet`.
- Outcomes apply to the *current* cache at commit time, so newer state from earlier commits is not lost.
- A stale late outcome is discarded and the returned `FeedState` reflects the current committed cache.
- Overlapping fetches are intentionally allowed (no single-flight deduplication).

## Limitations
- Sequence ordering is based on request-start order, not completion time or external clocks.
- A rejected late request returns the current committed state rather than its own discarded result.
- Internal sequencing fields are part of `FeedCache` (defaulted) so existing construction and `resolveFeed` behavior remain compatible.
- Concurrency tests use deterministic promise gates; no stress/scheduler fuzzing was performed.

## Check results
- `lake build Weather.Cache`: passed.
- `lake env lean --run Test.lean`: passed, ending with `ALL TESTS PASSED`.
- No `sorry`, custom `axiom`, or `unsafe` declarations added.
