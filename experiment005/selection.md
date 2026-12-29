# Experiment 005 — Selection report

2026-12-28 · Coordinator only · **0 of 2 eligible**

The independent curator and coordinator agree on both exclusions. The coordinator inspected the pinned tree, statements, C sources, organizer scripts and Dungeon generator as text. See [curator evidence](curator.md) for file paths, SHA-256 values and terms review. The curator found no explicit reuse grant. No candidate files are redistributed here.

## Qualification decisions

1. [Number Mashing](https://github.com/DownUnderCTF/Challenges_2024_Public/tree/f2797a33d8f5851508f37e854afceedf85eee8a3/beginner/number-mashing) asks players to find a winning numeric input. The organizer script supplies an input without specifying a rule it violates. The arithmetic raises a C representability issue, so the script alone cannot establish portable success either. Imposing a new rejection rule would leave no independently documented normal success case. No justified control was identified.
2. [Dungeon](https://github.com/DownUnderCTF/Challenges_2024_Public/tree/f2797a33d8f5851508f37e854afceedf85eee8a3/rev/dungeon) describes locked doors and an escape goal. The organizer models available moves and permitted state changes. There is no documented traversal of a forbidden door or other discrepancy. The C template has zero dimensions and depends on generated maze data. It cannot stand alone as the published instance. No justified control was identified.

## Tooling

Ubuntu WSL2, Linux 6.18.58.1-microsoft-standard-WSL2 x86_64. CBMC 6.11.0 (cbmc-6.11.0). Host GCC reports LP64 with 4-byte int, 8-byte long and 8-byte pointer. No verification target was configured.

~~~powershell
wsl -d Ubuntu -- bash -c '~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc --version; uname -smr; getconf LONG_BIT; gcc -dM -E - </dev/null | grep -E "__SIZEOF_(INT|LONG|POINTER)__"'
~~~

## Stopping decision

The [plan](PLAN.md) ends selection here. Only the coordinator and independent curator reviewed solution material. No supplied code ran and no challenge service was contacted. No verifier was instantiated, no specification or labels were frozen and no pair was checked. Requirement alignment, checker performance and false positives or negatives remain unmeasured. A replacement benchmark requires a separately stated scope.

Pi curator (deepseek/deepseek-flash) completed in 69.5 s, exit 0, 429,569 total tokens including cache reads, reported cost $0.026082.
