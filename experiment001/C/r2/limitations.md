# Limitations
- `resolveFeed` IO fetch-call behavior is tested dynamically with `IO.Ref`, not proved as an IO effect theorem; `resolveFeed_retries_after_error` proves the pure guard condition.
- Theorem 9 in r2/theorems.md is realized as the pure guard lemma `resolveFeed_retries_after_error`; it is not an IO-level theorem.
- Proofs are polymorphic over `α`; dynamic tests use `Nat`-valued caches.
- Timestamps are opaque strings; parsing/upstream validation out of scope.
- Clock rollback still triggers refresh; no clock monotonicity guarantee.
