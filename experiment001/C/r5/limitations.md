# Limitations
- Lean `resolveShared` IO effect behavior (actual scheduling/ref atomicity) is tested dynamically and by proof over pure `commitIfNewer`; there is no formal IO-concurrency semantics theorem in Lean here. Commit decision is a pure function executed inside one `IO.Ref.modifyGet` with no intervening IO.
- Ordering uses the `now` observation taken at entry of `resolveShared` as monotonic attempt timestamp; if callers supply equal timestamps, equal is accepted (not "older") and last commit at that timestamp wins.
- If a fetch is rejected as older, `resolveShared` returns `current.toStateAt nowMs` for the winning committed cache using the caller's observed `nowMs`, not a fresh clock read.
- `lastCommitMonoMs` is initialized `none`; caches built by hand without it accept the first shared commit. Existing `applyResult` now records commit timestamp (new field), which may show in `Repr` output.
- Clock monotonicity is assumed (`now` non-decreasing); if clock goes backwards, older-now calls are rejected once a newer commit exists.
- Proofs polymorphic over `α`; dynamic tests use `Nat`-valued feed caches.
- No synchronization mechanism beyond single `IO.Ref` operations; overlap is intentionally allowed without in-flight deduplication.
