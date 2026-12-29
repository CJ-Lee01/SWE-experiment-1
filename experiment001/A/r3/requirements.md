# Release 3 requirements
- Replace immediate retry after failure with exponential backoff: 1000ms after a failed attempt, doubling (1000, 2000, 4000, 8000) capped at 8000ms.
- Backoff is measured from the failed attempt timestamp; deadline is inclusive (retry at failedAt + delay).
- `forceRefresh` bypasses backoff (and TTL) as before.
- A successful fetch resets backoff state (error cleared, failure count/timestamp cleared).
- Backoff applies even when no prior good value exists (unavailable cache).
- Preserve release 1/2 behavior otherwise: last good value and both success times preserved on failure; stale with data/timestamp when prior good exists; unavailable with none otherwise; clear error on later success; TTL and clock-regression refresh; forced refresh fallback.
- Preserve public `resolveFeed` signature and Weather/Domain.lean unchanged.
- Tests in Test.lean importing Weather.Cache; no formal proofs.
