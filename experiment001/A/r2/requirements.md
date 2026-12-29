# Release 2 requirements
- Retry immediately after ANY failed fetch/refresh, even within TTL.
- Preserve release 1 behavior: last good value and both success times on failure; stale with data/timestamp when prior good exists; unavailable with none otherwise; clear error on later success; TTL and clock-regression refresh; forced refresh fallback.
- Preserve public resolveFeed signature and Weather/Domain.lean unchanged.
- Tests in Test.lean importing Weather.Cache; no formal proofs.
