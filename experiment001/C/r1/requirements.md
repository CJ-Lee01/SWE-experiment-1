# Requirements — Release 1
- On failed refresh, preserve `lastGood`, `lastSuccessAt`, `lastSuccessMonoMs`; record `lastError`.
- Derive public state: cached value + error -> `stale`; no cached value -> `unavailable`.
- Refresh when cache missing, timestamp missing, clock moved backwards, or TTL elapsed.
- Preserve prior public `resolveFeed` signature and `Weather.Domain` unchanged.
- Prove universal properties in `Weather/Cache.lean`; tests in `Test.lean`; no sorry/axioms/unsafe.
