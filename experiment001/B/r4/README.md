# Release 4 — stale data age ceiling

Suppress stale fallback data at age >= 60000 ms by returning `unavailable` with no
data while retaining the cache unchanged, including during active backoff.

Artifacts:
- `analyze.md` — release-4 analysis.
- `contract.md` — prose requirements (written before implementation).
- `develop.md` — implementation decisions.
- `qa.md`, `checks.log` — checks and results.
- `review.md` — review record.
- `Weather-Cache.lean`, `Test.lean` — post-check snapshots.
