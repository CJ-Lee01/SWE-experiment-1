# Limitations
- TTL behavior checked with controlled monotonic timestamps, not real wall-clock IO.
- No formal proofs added; verification is by executable tests and build.
- Fetch failures modeled as `Except.error String`; transport details remain outside this module.
