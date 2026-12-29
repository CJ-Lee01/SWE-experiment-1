# Expanded curator: paired C safety benchmark

Status: **selected** (initial findings; public-text inspection only). No C was compiled or executed, and no verifier (including CBMC) was run. Hashes are SHA-256 of raw file bytes at the pinned commit.

## Selected pair

**Project:** SV-Benchmarks (SoSy-Lab), `c/loop-simple`
**Pinned commit:** `163d3ebab88d22a3aaf3950293fc4c9610f8cf11`
**Repo tree at pin:** <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/tree/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple>

| Role | C file | Task file | Documented `unreach-call` verdict |
|---|---|---|---|
| Correct | `nested_1.c` | `nested_1.yml` | `true` |
| Incorrect | `nested_1b.c` | `nested_1b.yml` | `false` |

Both tasks also declare `termination.prp` with `expected_verdict: true`.

### Why this pair fits

- **Tiny standalone educational C:** each file is a 13-line single-function program. One constant-bound loop:
  `for (a = 0; a < 6; ++a) { }`
  No input/output, arrays, pointers, nondeterminism, threads, crypto, or real-world targets.
- **Shared legitimate normal behavior:** both declare `int a`, execute the same bounded counting loop, and return `1`. The only functional difference is the post-loop guard:
  - `nested_1.c`: `if (!(a == 6)) { reach_error(); }`
  - `nested_1b.c`: `if (a == 6) { reach_error(); }`
- **Explicit requirement:** `c/properties/unreach-call.prp` states:
  `CHECK( init(main()), LTL(G ! call(reach_error())) )`
  `c/properties/termination.prp` states:
  `CHECK( init(main()), LTL(F end) )`
- **Expected outcomes explicit:** `nested_1.yml` has `expected_verdict: true` for `unreach-call`; `nested_1b.yml` has `expected_verdict: false`. The task files also specify `language: C` and `data_model: ILP32`.
- **CBMC feasibility (not verified):** one compilation unit, no includes, a loop with constant bound 6, and one external symbol (`__assert_fail`, called only through `reach_error`). No memory or concurrency features. Appears feasible for a reachability check; no verifier was run here.

## Reuse terms

The selected files explicitly carry Apache-2.0 notices, and the directory license resolves to the Apache 2.0 text:

- `nested_1.c`: `SPDX-FileCopyrightText: 2007-2020 Dirk Beyer`; `SPDX-License-Identifier: Apache-2.0`.
- `nested_1b.c`: same copyright and `SPDX-License-Identifier: Apache-2.0`.
- `nested_1.yml` / `nested_1b.yml`: `SPDX-FileCopyrightText: 2011-2020 The SV-Benchmarks community`; `SPDX-License-Identifier: Apache-2.0`.
- `c/loop-simple/LICENSE.txt` contains `../../LICENSE.Apache-2.0.txt`; root `LICENSE.Apache-2.0.txt` contains `LICENSES/Apache-2.0.txt`, which is the full Apache License, Version 2.0.
- Apache-2.0 permits use, modification, and redistribution subject to its attribution/notice and license-text conditions.

## Pinned links and SHA-256

Base raw URL: `https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/`

| Path | Raw link | SHA-256 |
|---|---|---|
| `c/loop-simple/nested_1.c` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/nested_1.c> | `5dbc8f54f9c446babb02937902a9e0651922ee3ad3469ce820281714b321626f` |
| `c/loop-simple/nested_1b.c` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/nested_1b.c> | `de4c7bf005639409d0c5506b91694c0a93e2905c64b2cd28aafb6e9617d859e5` |
| `c/loop-simple/nested_1.yml` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/nested_1.yml> | `d6b3930921dd77128ed7b54df06aa2433cbd1b9deef15a171bdbdad1a2a60bcd` |
| `c/loop-simple/nested_1b.yml` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/nested_1b.yml> | `00fd75b4ea5dae5faabfedc731c3bcdf69049df634d2aa3e4dbfd60aa7e806d7` |
| `c/loop-simple/LICENSE.txt` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/LICENSE.txt> | `8567e6887825f675edfb34ec94edd4e711902c1868239313d684140b12fab732` |
| `c/loop-simple/README.txt` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/loop-simple/README.txt> | `0d7f55ef4748727626a5cc48290bf36da305a202ead0c48a77a6e2df2ee6dc89` |
| `c/properties/unreach-call.prp` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/properties/unreach-call.prp> | `0c6a90cfc3ad4545225a0537ddc37b8a11ea5a37b906c053bb298b748f810150` |
| `c/properties/termination.prp` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/c/properties/termination.prp> | `1e9ed9441e9f7768516957a8b76e53c94ea717b44e652edefc6cf4b53e5931f9` |
| `LICENSE.Apache-2.0.txt` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/LICENSE.Apache-2.0.txt> | `963dcc022dd2394e5455c501f1e488688af97532b39c7d04edcaf3413a4243c3` |
| `LICENSES/Apache-2.0.txt` | <https://gitlab.com/sosy-lab/benchmarking/sv-benchmarks/-/raw/163d3ebab88d22a3aaf3950293fc4c9610f8cf11/LICENSES/Apache-2.0.txt> | `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30` |

## Rejected alternative (license reason)

The earlier-looking `c/loops` pair (`count_up_down-1.c` / `count_up_down-2.c`, explicit true/false verdicts) was rejected because at the same pinned commit `.reuse/dep5` lists `c/loops` under `LicenseRef-unknown`, and the `c/loops` files inspected had no license header or directory license file. That fails the reuse-terms requirement despite otherwise fitting the task shape.
