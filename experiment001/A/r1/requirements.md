# Release 1 requirements
- Preserve last good cached value and both success times on failed refresh.
- Failed refresh with prior good data reports `stale` with data and last success timestamp.
- Failed refresh without prior good data reports `unavailable` with no data/timestamp.
- Retry upstream after a failed refresh; clear error on later success.
- Preserve existing public `resolveFeed` signature and `Weather/Domain.lean` unchanged.
- Tests live in `Test.lean` importing `Weather.Cache`; no formal proofs.
