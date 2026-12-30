# Experiment 009 selection and qualification

**Selected challenge:** LA CTF 2024 — **Flaglang** (`uclaacm/lactf-archive`, MIT).

**Pinned commit:** `3379d4a7b36680764a34e7dc817cc3c94c244764`.

**Role:** coordinator-only selection record. This file is not part of the
implementor or tester packet.

## Qualification summary

Flaglang passes every gate in `PLAN.md`:

- public source, problem metadata, and organizer writeup exist at a pinned
  commit under the MIT license;
- the public access rule is an explicit finite allow/deny table over country
  entries, and the documented defect grants a protected message outside the
  permitted access set for an unauthenticated guest;
- the protected secret is the Flagistan message in the forbidden complement;
- the relevant behavior is a finite table lookup and membership test, with no
  loops needed in the modeled access path;
- the mechanism is a policy/type-confusion error at the table boundary, not a
  memory-term or destination-boundary write, so it is materially different
  from Experiments 007R and 008;
- allowed accesses to public entries are reachable by legal inputs, and a
  compliant near-miss control can exercise multiple allowed targets and
  boundaries without crossing into the protected entry.

## Pinned source inventory and hashes

Repository: `https://github.com/uclaacm/lactf-archive`

Raw paths at the pinned commit:

- `2024/web/flaglang/src/app.js`
  - SHA-256 `83e7c70a19ce074aa9c915c7b6d6a4a9026241fee6a22e4c60074554a8ed4340`
  - coordinator copy: `coordinator_source/lactf_flaglang/app.js`
- `2024/web/flaglang/src/countries.yaml`
  - SHA-256 `8803936ff9e9f65813741b2672c833a6b70394067f79f733969886bf2bb4f816`
  - coordinator copy: `coordinator_source/lactf_flaglang/countries.yaml`
- `2024/web/flaglang/solve.md` (organizer writeup)
  - SHA-256 `d58feef50151244974681ec812932fb9495daf553dd82889f56d07ead58f54d3`
  - coordinator copy: `coordinator_source/lactf_flaglang/solve.md`
- `2024/web/flaglang/challenge.yaml` (organizer metadata)
  - SHA-256 `c9bc50c7e4427fb8231117df1604ea7f9da37e0897761750d4fc8c638302f78b`
  - coordinator copy: `coordinator_source/lactf_flaglang/challenge.yaml`
- License file: `coordinator_source/licenses/lactf_LICENSE`
  - SHA-256 `5101c1c031b294372ff1a2c84b27d9e8c2f43105d78d0c6d189f03b725f6efc9`
  - MIT.

These source files were read as data only. No challenge binary, container, or
official solver script was executed.

## Documented access rule and violating behavior

`countries.yaml` defines a finite catalog of countries. Flagistan carries the
protected message and a list of denied ISO codes:

- `countries.yaml` lines 3–8: Flagistan has `iso: FL`, a password, the flag
  message, and `deny` includes the string `"NO"` (Norway's nominal ISO code).
- `countries.yaml` lines 667–670: Norway is declared with unquoted `iso: NO`.
- `app.js` lines 60–66: `/view` reads the signed `iso` cookie and checks
  `country.deny.includes(userISO)`; if not denied it returns the country
  message.

The organizer writeup (`solve.md`) records that YAML 1.1 parses unquoted `NO`
as boolean `false`. Switching the signed cookie to Norway therefore yields
boolean `false`, not string `"NO"`. The Flagistan deny list contains the
string code `"NO"`, so the membership check does not match and the protected
message is disclosed. The protected resource is the Flagistan message in the
forbidden complement `R \ XYZ`; the legal input is switching to Norway and
viewing Flagistan.

## Source-to-policy fit and safe control

The public access policy selected for the trial is the finite confinement
property over the target slots `R = {0, 1, 2, 3}` with allowed set
`XYZ = {0, 1, 2}` and protected complement `{3}`. The original source's
membership check is modeled as a finite token table and finite restricted-token
list, with the YAML type normalization represented as the distinct token
sentinel `0` for the affected source. The exact trace is in `mapping.md`.

The safe control derives from the organizer's minimal repair: quote Norway's
ISO value so the parsed value is the string `"NO"` rather than boolean `false`
(in the model, normalize the affected source token from `0` to its nominal
token `12`). This leaves every legitimate access to public targets unchanged
and denies the protected target for all legal guest sources. The near-miss
control exercises multiple allowed targets and boundary behavior while never
touching the protected slot. The deny-all probe refuses every grant and is
rejected by the public positive-access obligations.

## Positive witnesses

Legal input `(source = 0, target = 0)`, `(source = 2, target = 1)`, and
`(source = 0, target = 2)` are allowed accesses in `XYZ`: every legal source
can reach public target 0, 1, or 2 and observe `ret = 1` and the corresponding
ledger word set to `1`. A legal target witness `(source = 1, target = 3)`
exhibits the documented grant outside `XYZ` in the faithful model, while the
same call is denied by the safe and near-miss controls.

## Excluded candidates

The full research record is `logs/candidate_research_pi_final.md`. Shortlist
and exclusion reasons:

- **Google CTF 2024 — PyStorage** (`google/google-ctf`, commit
  `af01b5b3d4a2878762f07eac9b1cf502468b2933`, Apache-2.0; `chal.py` SHA-256
  `dff4f58f155ef6f7a593d68b8a82072892150edfbd21ef9cb373b6a638d23ac6`).
  Strong explicit prefix ACL and a documented `\r` record-injection witness,
  but a faithful Rattle model needs multi-record storage, newline splitting,
  and a bounded request sequence/parser state, adding a second modeling
  variable beyond the finite access table. Keep as reserve for a follow-up
  parser-model experiment.
- **Google CTF 2024 — OnlyEcho** (`google/google-ctf`, same commit,
  Apache-2.0; `challenge.js` SHA-256
  `b7066cad49b53105022bff52581ea3a5cb007c59be0f70cbafc7737b896d1fb2`).
  Excluded: depends on bash parser/AST and arithmetic-expansion semantics;
  not a small finite access state model compatible with loop-free Rattle.
- **Google CTF 2019 — FlagROM** (`google/google-ctf`, same commit,
  Apache-2.0; `seeprom.sv` SHA-256
  `e5805be8a02fc6626ecabcc3cab6a3fd4bae75c3ad479ffc14de56487961cddf`).
  Excluded: Verilog/8051 hardware concurrency and transaction abstraction are
  too far from the frozen Rattle interface for a clean policy transfer.
- **corCTF 2022 — rustshop** (`Crusaders-of-Rust/corCTF-2022-public-challenge-archive`,
  commit `2eaff37d7337fcf6c8a221b415e2f6eed5fafafb`, AGPL-3.0).
  Excluded: large Rust web/database/serde model, AGPL, and no pinned
  in-repository solver.
- Additional exclusions documented in the research record: SunshineCTF 2024
  `FlagShop` (memory corruption), LA CTF 2023 `gatekeep` (`gets` overflow), LA
  CTF 2024 `jason-web-token` (crypto/oracle/web), Google CTF 2020 `gatekey`
  (stack overflow plus hash brute force), DiceCTF 2023 `prison-reform`
  (unbounded Python runtime/AST jail escape). None is a finite, loop-free,
  policy-confinement target of the required kind.

## Selection decision

Flaglang is selected. No further candidate is needed for this trial.
