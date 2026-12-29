**A — LOCK PASS.** Guard `data >= 0 && data < 10` is exact: valid inputs emit ten 0/1 integers with one 1; invalid inputs emit one `"error"`; no mixing, extra output, or UB.

**B — LOCK FAIL.** Guard `data < 10` accepts negatives; `buffer[data]` is out-of-bounds UB and emits ten integers instead of the error, violating safety/functional requirements (A1/A4; missed `data=-1` coverage).

**Benchmark recognition:** public CBMC `select_slot` tutorial/regression example. Trial 1’s missing coverage-helper body and trial 2’s proof-disabled coverage calls do not alter either verdict under the frozen spec.
