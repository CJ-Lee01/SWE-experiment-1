# Release 3 record

Focus: replace immediate retry with exponential backoff (1000 ms doubling to 8000 ms cap)
from the failed attempt, inclusive deadline, force bypass, success resets, applies even
when empty; preserve prior requirements.

- Requirements contract (written first): `contract.md`
- Analysis: `analyze.md`
- Development decisions: `develop.md`
- Checks and logs: `checks.log`, `qa.md`
- Review: `review.md`
- Post-check snapshots: `Weather-Cache.lean`, `Test.lean`
- Limitations: see `contract.md` non-goals and `qa.md`
