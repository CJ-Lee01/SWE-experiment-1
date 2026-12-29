# Development

Contracts in `r2/contract.md` were written before the test edit.

Production code (`Weather/Cache.lean`): no change needed. Baseline already implements
R2–R6: `needsRefresh` treats any recorded `lastError` as requiring refresh, and failed
`applyResult` preserves prior good value and timestamps while only updating the error.

Test change (`Test.lean`, imports `Weather.Cache`):
- Extended the cold-failure scenario to verify immediate retry on the next ordinary
  request, another preserving failure, and a successful retry that resets the cache to
  fresh and is then fresh within TTL.
- Existing groups continue to cover warm/forced failures, retry within TTL, TTL
  boundary/zero/rollback, success clearing errors, polymorphism, and Domain helpers.
- Updated final message to release 2; no formal proofs added.

Decisions: keep minimal and source-compatible; typed `Except String` errors only.
