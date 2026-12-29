# Checks
- `lake build Weather.Cache` -> success (see build.log).
- `lake env lean --run Test.lean` -> exit 0, all passes, `ALL TESTS PASSED` (see test.log).
- Verified Weather/Domain.lean unchanged (not modified).
- Verified public `resolveFeed` signature unchanged.
- Snapshotted Weather/Cache.lean -> r3/Cache.lean and Test.lean -> r3/Test.lean after checks.
- Coverage includes release 1/2 behavior (fresh TTL, stale/unavailable fallback, preserved timestamps/value, cleared error, clock regression, forced refresh) plus release 3 backoff 1000/2000/4000/8000 cap, inclusive deadlines, just-before-deadline no fetch, force bypass, success reset, and empty-cache backoff.
