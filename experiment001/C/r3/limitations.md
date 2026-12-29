# Limitations
- `resolveFeed` IO fetch-call effects are tested dynamically with `IO.Ref`, not proved as an IO-effect theorem; pure guard lemmas (`resolveFeed_guard_force_bypasses_backoff`, `resolveFeed_guard_backoff_blocks`) prove the guard condition.
- Proofs are polymorphic over `α`; dynamic tests use `Nat`-valued caches.
- Timestamps are opaque strings; parsing/upstream validation out of scope.
- For a failed cache, a clock reading before `failedAt` is before the backoff deadline and does not retry; this supersedes R2 immediate retry. Clean (non-failed) caches still refresh on clock rollback.
- Backoff saturates at 8000 ms and failureCount is unbounded Nat (no overflow concern in Lean); force-forced failures count as consecutive failures and advance backoff.
- `backoffMs 0` and `backoffMs 1` both yield 1000 ms; recorded failures start at count 1.
