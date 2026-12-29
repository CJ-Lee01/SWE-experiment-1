# Analysis (role: analyst)

- Current release-2 behavior: `FeedCache.needsRefresh` returns `true` whenever
  `lastError` is present, so every non-forced call retries immediately. This must be
  replaced by time-based exponential backoff.
- State needed: consecutive failure count and failure monotonic time. Both added to
  `FeedCache` with defaults (`0`, `none`) so existing constructors stay valid.
- Where time passes: `resolveFeed` already reads `now : IO Nat` before deciding, so
  all decisions can use that single observation; no extra clock reads.
- `needsRefresh` is the single eligibility predicate; folding backoff into it keeps
  `resolveFeed` unchanged apart from documentation and avoids double logic.
- Backoff is per-cache (per feed); force bypass is checked in `resolveFeed`, so
  `needsRefresh` alone always reports false during active backoff.
- Legacy caches with `lastError` set but no failure metadata must still refresh, so
  missing metadata with an error is treated as "retry due".
- Risky edges: inclusive deadline equality, 8000 cap, clock rollback before deadline,
  cold cache backoff, force failure advancing backoff, success reset.
