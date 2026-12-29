# Decisions (sequential roles)
- Analyze: needsRefresh already includes lastError.isSome, so any recorded failure bypasses TTL and forces retry; applyResult keeps lastError on failure and clears it on success. No implementation gap found.
- Develop: Weather/Cache.lean unchanged from release 1 (verified byte-identical); no new proof files. Test.lean extended.
- QA: Added release 2 cases for retry within TTL after forced failure, and consecutive failures each triggering immediate retry until success, preserving prior assertions.
- Review: Signatures and Domain unchanged; tests remain in Test.lean importing Weather.Cache.
