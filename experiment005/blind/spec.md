**Preconditions:** One invocation with any signed 32-bit `data`; output sink accepts ten integers or an error signal.

**Safety:** Emit exactly one permitted outcome: either ten integers, each 0 or 1 with exactly one 1, or an unavailable-slot error—never both. No slot outside 0–9 is selected; no undefined behavior or extra output.

**Functional:** If `0 ≤ data ≤ 9`, emit ten integers in slot order, with 1 at index `data` and 0 elsewhere. Otherwise signal “unavailable slot.”

**Permitted outcomes:** Valid selection output or error signal, exclusively.

**Required normal example:** `data = 3` → `0,0,0,1,0,0,0,0,0,0`.

**Recognition/leakage:** The outcome reveals whether `data` is in range and, when valid, the selected index. No additional state or information is exposed.
