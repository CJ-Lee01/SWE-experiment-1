# Limitations
- IO fetch-call behavior is tested dynamically with `IO.Ref`, not proved as an IO effect theorem.
- `resolveFeed` is exercised with `Nat`-valued caches in tests; proofs are polymorphic over `α`.
- Timestamp parsing/upstream schema validation is out of scope; timestamps are treated as opaque strings.
- Clock rollback triggers a refresh by definition; no separate clock-monotonicity guarantee is assumed.
