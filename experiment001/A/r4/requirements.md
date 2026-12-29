# Release 4 requirements
- Suppress stale cached data at age >= 60000ms compared with last successful fetch timestamp (`now - lastSuccessMonoMs`).
- Suppressed state returns status `unavailable` with `data := none`, retaining the cache (`lastGood`, success/failure metadata, error).
- Suppression applies during failure backoff without triggering extra fetches.
- Recovery via a later successful fetch restores fresh data and clears error.
- Preserve prior releases: TTL fresh reuse (fresh data within TTL is not suppressed by age), stale fallback under 60000ms, exponential backoff 1000/2000/4000/8000ms inclusive deadlines, force bypass, clock-regression refresh, public `resolveFeed` signature, and `Weather/Domain.lean` unchanged.
- Tests in `Test.lean` importing `Weather.Cache`; no formal proofs.
