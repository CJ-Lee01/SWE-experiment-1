# Limitations
- Executable mocked-IO tests only; no formal proofs, real network, or real timing.
- Suppression intentionally targets stale fallback (cached value with recorded error); fresh TTL-cached data is not age-suppressed.
- Suppressed `FeedState` retains `lastSuccessAt` metadata alongside `unavailable` and `data := none`.
- Suppression threshold is fixed at 60000ms inclusive and not configurable via `resolveFeed`.
