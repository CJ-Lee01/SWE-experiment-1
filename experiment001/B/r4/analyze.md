# Analysis (role: analyst)

- Release-3 behavior serves cached good data as `stale` for as long as an error is
  recorded, including throughout active backoff; stale data can remain visible forever.
- Release 4 adds an age ceiling for stale fallback data: once the cached success is at
  least 60000 ms old, the public feed state must be `unavailable` with no data, while
  the `FeedCache` itself is retained unchanged (good value, success times, error, and
  backoff metadata remain for future refresh decisions).
- The suppression must also apply when a non-forced call skips fetching during active
  backoff, so it cannot be attached only to the fetch/apply path.
- `resolveFeed` already observes `nowMs` once; the same observation determines the
  feed-state projection. `toState` keeps its existing signature/behavior for source
  compatibility, and a new `toStateAt` projection receives `nowMs`.
- A rollback observation (`nowMs < lastSuccessMonoMs`) has no positive age and is not
  suppressed. Only `stale` fallback data is subject to the ceiling; fresh data and
  cold/missing data behave as before.
- Edge cases: exactly 60000 ms suppresses (inclusive), 59999 ms does not; failure and
  active backoff after the threshold both suppress; force failures also suppress state
  while retaining cache; a later success restores fresh data.
