# Release 5 — Lean theorem statements (written before implementation changes)

All statements concern actual functions/types in `Weather/Cache.lean`.
Release 5 adds `lastCommitMonoMs : Option Nat := none` to `FeedCache` and
`FeedCache.commitIfNewer` (used atomically by `resolveShared` to decide whether
a completed fetch outcome may overwrite the shared cache).

1. `applyResult_ok_sets_commit`: For every `c nowMs value timestampOf`,
   `(c.applyResult nowMs (.ok value) timestampOf).lastCommitMonoMs = some nowMs`.

2. `applyResult_error_sets_commit`: For every `c nowMs err timestampOf`,
   `(c.applyResult nowMs (.error err) timestampOf).lastCommitMonoMs = some nowMs`.

3. `commitIfNewer_rejects_older_strict`: For every `c nowMs result timestampOf
   prev`, if `c.lastCommitMonoMs = some prev` and `nowMs < prev`, then
   `c.commitIfNewer nowMs result timestampOf = c` (the entire shared cache is
   unchanged: no good value, timestamp, error, backoff, or commit field changes).

4. `commitIfNewer_rejects_older_preserves_fields`: Corollary of item 3 spelling
   out that, when `nowMs < prev`, `lastGood`, `lastSuccessAt`,
   `lastSuccessMonoMs`, `lastError`, `failureCount`, `lastFailureMonoMs`, and
   `lastCommitMonoMs` are all preserved.

5. `commitIfNewer_accepts_newer_or_equal`: For every `c nowMs result timestampOf`,
   if either `c.lastCommitMonoMs = none` or `c.lastCommitMonoMs = some prev` with
   `prev ≤ nowMs`, then
   `c.commitIfNewer nowMs result timestampOf = c.applyResult nowMs result timestampOf`.

6. `commitIfNewer_commit_monotone`: For every `c nowMs result timestampOf`,
   when `c.lastCommitMonoMs = some prev`, the resulting cache has
   `lastCommitMonoMs = some q` with `prev ≤ q` (commit timestamp never moves
   backwards; rejected older commits keep `q = prev`, accepted commits set
   `q = nowMs ≥ prev`).

7. `commitIfNewer_ok_commit`: For every `c nowMs value timestampOf`, whenever the
   commit is accepted (none or `prev ≤ nowMs`), the resulting cache has
   `lastGood = some value`, `lastSuccessMonoMs = some nowMs`,
   `lastCommitMonoMs = some nowMs`, `lastError = none`, `failureCount = 0`,
   `lastFailureMonoMs = none`.

8. `commitIfNewer_error_commit`: For every `c nowMs err timestampOf`, whenever the
   commit is accepted, the resulting cache has `lastError = some err`,
   `lastCommitMonoMs = some nowMs`, `lastFailureMonoMs = some nowMs`,
   `failureCount = c.failureCount + 1`, and preserves `lastGood`,
   `lastSuccessAt`, and `lastSuccessMonoMs`.

9. `commitIfNewer_older_error_does_not_overwrite_newer`: Specialization of item 3
   to `.error err`: if `c.lastCommitMonoMs = some prev` and `nowMs < prev`,
   then the resulting cache preserves the newer committed `lastGood`,
   `lastSuccessAt`, `lastSuccessMonoMs`, `lastError`, and `lastCommitMonoMs`.

10. `commitIfNewer_older_ok_does_not_overwrite_newer`: Specialization of item 3
    to `.ok value`: if `c.lastCommitMonoMs = some prev` and `nowMs < prev`,
    then the resulting cache preserves the newer committed value and success
    timestamp, and does not record the older value as `lastGood`.

11. Preserved prior theorems: all R1–R4 theorems in `Weather/Cache.lean` remain
    valid with the same names and statements.

Main theorem item 3 states the universal safety property "an older completion
can never overwrite a newer committed result"; items 1–2, 5–10 establish the
actual commit/apply behavior that `resolveShared` relies on.
