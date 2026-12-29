# Checks
- `lake build Weather.Cache` -> exit 0 (r4/build.log).
- `lake env lean --run Test.lean` -> exit 0, ALL TESTS PASSED (r4/test.log, 130 PASS lines).
- `Weather/Domain.lean` unchanged; sha256 `992d349cd948bdb0b5e079706197c0aea1d629c2ee805f4048c9d200a0ec410e`.
- Public `resolveFeed` signature unchanged; `Weather/Cache.lean` and `Test.lean` snapshotted into r4 after checks.
