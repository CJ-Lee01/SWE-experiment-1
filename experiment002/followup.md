# Experiment 002 Follow-up Setup

Supplemental feasibility only. This follow-up does not change or replace the original D trial results; the original D reviewer timeouts stand. No original trial files were edited.

## Setup

- **E1** was created from the common baseline:
  - `Weather/Cache.lean` copied from `../experiment001/A/r4/Weather/Cache.lean`
  - `Test.lean` copied from `../experiment001/A/r4/Test.lean`
  - `Weather/Domain.lean`, `lean-toolchain`, and `lakefile.toml` copied from `../experiment001/base/`
  - `Draft.md` copied from `D1/Draft.md` only
- **E2** was created from the same common baseline:
  - `Weather/Cache.lean` copied from `../experiment001/A/r4/Weather/Cache.lean`
  - `Test.lean` copied from `../experiment001/A/r4/Test.lean`
  - `Weather/Domain.lean`, `lean-toolchain`, and `lakefile.toml` copied from `../experiment001/base/`
  - `Draft.md` copied from `D2/Draft.md` only

No `Notes.md`, implementation, or other files were copied from D1 or D2. Verified by SHA-256 that both E1 and E2 share the identical common baseline and that each `Draft.md` matches its source.

## Build Verification

`lake build Weather.Cache` succeeded in both E1 and E2:

- E1: `Weather.Domain` and `Weather.Cache` built successfully.
- E2: `Weather.Domain` and `Weather.Cache` built successfully.

## Follow-up Protocol

- Same drafts (E1 uses D1's draft; E2 uses D2's draft) and common baseline.
- New independent reviewers get **150s**, with the first written review required by **45s**.
- Fresh developers get **180s**.
- Same judge (`Judge.lean` and `Race.lean`) as the original experiment.
- Supplemental feasibility evaluation only; no original trial edits.
