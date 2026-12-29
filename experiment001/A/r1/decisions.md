# Decisions
- Analyze: existing applyResult/toState already preserved lastGood/lastSuccessAt/lastSuccessMonoMs and differentiated stale vs unavailable.
- Gap: needsRefresh ignored lastError, so after a force-refresh failure inside TTL the next request reused stale data instead of retrying, contradicting the documented retry behavior.
- Develop: added `cache.lastError.isSome` to needsRefresh; kept all signatures and Domain unchanged.
- QA: added executable tests for fresh hit, TTL boundary, failed TTL/forced refresh preservation, stale/unavailable, retry, recovery, and clock regression.
- Review: minimal reversible change; no proof obligations; public API preserved.
