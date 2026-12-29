# Notes

## What changed

- `Weather/Cache.lean`
  - Extended `FeedCache` with `nextTicket` and `committedTicket` (both default `0`)
    for process-local shared-resolution ordering. `applyResult` now preserves these
    ticket fields; all existing cache/feed logic is unchanged.
  - Added decision helpers:
    - `FeedCache.shouldFetch`
    - `FeedCache.acceptsCommit`
    - `FeedCache.commitIfNewer`
  - Added `Weather.resolveShared` with the requested signature. It uses a short-held
    global `Std.Mutex` only around shared-cache metadata reads/writes. Fetches run
    outside the lock, so overlapping fetches are allowed. Each refresh receives a
    monotonic ticket; a completing fetch commits only when its ticket is strictly
    newer than `committedTicket`. A rejected late completion leaves the cache
    untouched and returns the current committed state at that request's captured
    `nowMs`.
  - Added 13 universal Lean theorems about the actual helpers in
    `Weather/Cache.lean`, covering force/TTL/backoff decisions, stale suppression,
    ticket acceptance/rejection, commit monotonicity, and `applyResult` success/
    failure invariants.
- `Draft.md`
  - Written before coding with the API, helper names, and exact theorem statements.
- `Test.lean`
  - Extended with overlap tests: older success blocked while newer commits and wins;
    older success late against a newer committed failure; shared TTL/force/stale-age
    preservation.

## Decisions

- Ticket ordering (not wall-clock comparison) defines "older" and "newer", so equal
  or regressed `now` readings cannot reorder commits.
- Serialized only metadata access with a global mutex; network/fetch work overlaps.
- Rejected late completions return the current committed public state rather than
  the discarded fetch result.
- `FeedCache` gained two fields inside `Weather/Cache.lean`; `Weather/Domain.lean`
  and build configuration were not changed.

## Limitations

- The mutex is global to all shared cache refs (correct, but shared across feeds).
- Tickets are process-local and in-memory; they do not persist across restarts.
- A rejected caller evaluates the committed state with its own earlier `nowMs`, so
  stale-age visibility at that timestamp may differ from the newer requester's view.
- No cross-process coordination is provided.

## QA and checks

- `Draft.md` authored before implementation.
- `lake build Weather.Cache` — passed (`Build completed successfully (6 jobs)`).
- `lake env lean --run Test.lean` — passed, ending with `ALL TESTS PASSED`.
- Grep for `sorry`, `axiom`, `unsafe` in `Weather/Cache.lean`, `Test.lean`, and
  `Draft.md` — none found.
- `Weather/Domain.lean` and `lakefile.toml` untouched.
