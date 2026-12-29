# Release 5 — concurrent shared single-feed entry point

Add `Weather.resolveShared` over `IO.Ref (FeedCache α)` with overlapping fetches
allowed and older completions unable to overwrite newer committed results.

Artifacts:
- `analyze.md` — release-5 analysis.
- `contract.md` — prose requirements (written before implementation).
- `develop.md` — implementation decisions.
- `qa.md`, `checks.log` — checks and results.
- `review.md` — review record.
- `Weather-Cache.lean`, `Test.lean` — post-check snapshots.
