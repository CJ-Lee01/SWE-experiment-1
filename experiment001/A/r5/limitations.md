# Limitations
- Executable mocked-IO tests only; no formal proofs, real network, or real timing.
- Revision tracking is stored in a new defaulted `FeedCache.revision` field rather than external metadata.
- Overlapping calls are not deduplicated; each may issue its own fetch (allowed by requirements).
- Rejected stale completions return the currently committed state at the rejecting caller's `nowMs`, not the discarded result.
