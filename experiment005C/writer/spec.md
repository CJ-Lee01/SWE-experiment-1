# Spec

**Invariant:** At every attempted write to `slot[i]`, the actual signed index obeys `0 <= i < 10`; no write may target memory before `slot[0]` or after `slot[9]`.

**Pre-write assertion (C):** `assert(i >= 0 && i < 10);`

**Positive normal case:** A valid request selects an in-range slot, e.g. `i = 0`, and the write stays within the ten slots.

**Prior benchmark recognition:** CWE-787 out-of-bounds write, negative-index array write.
