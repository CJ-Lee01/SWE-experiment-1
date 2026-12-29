# QA record (role: QA)

Checks from repository root (see `checks.log`):
- `lake build Weather.Cache` — exit 0, build completed successfully.
- `lake env lean --run Test.lean` — exit 0, no warnings,
  "All Weather.Cache release-4 tests passed (9 groups)."

Coverage against `contract.md`:
- R1/R7: polymorphic `resolveFeed` signature, defaults, Domain helpers, `toState`
  compatibility, `FeedCaches`, timestamp helpers.
- R2/R3/R4/R5/R6/R8: all release-1/2/3 groups retained and passing (TTL/rollback,
  success reset, failure preservation, cold backoff, force bypass, delay schedule,
  inclusive deadlines, `needsRefresh`).
- R9: exact 60000 ms suppression and 59999 ms retention; suppressed state has
  `status := .unavailable`, `data := none`, retained `lastSuccessAt`/`error`; returned
  `FeedCache` and backoff metadata unchanged (`sameNat`); suppression during active
  backoff with skipped fetch; forced failure suppression; clock rollback not
  suppressed; fresh old data unaffected; success restores fresh; legacy `toState`.

Limitations: executable example tests only, no formal proofs, no real clock/network/
concurrency; typed `Except String` failures only.
