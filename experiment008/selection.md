# Experiment 008 — Challenge qualification and selection

**Selection status:** 1 candidate passes all gates and is frozen for the blind
transfer trial.

**Selected challenge:** LA CTF 2025 `library`

**Selection date:** 2026-12-30

## Qualification gates

Each candidate was inspected as text only. No supplied binary or solver script
was executed. Pinned raw files were fetched from the commit SHAs below into
`coordinator_source/` (coordinator space only).

## Selected candidate

### LA CTF 2025 — `library`

- **Repository:** https://github.com/uclaacm/lactf-archive
- **Pinned commit:** `3379d4a7b36680764a34e7dc817cc3c94c244764`
- **Commit check:** `git ls-remote` returned this SHA as repository `HEAD` on
  2026-12-30.
- **License:** MIT (`LICENSE`, Copyright (c) 2024 ACM at UCLA; SHA-256
  `5101c1c031b294372ff1a2c84b27d9e8c2f43105d78d0c6d189f03b725f6efc9`).
- **Problem statement:** `2025/pwn/library/challenge.yaml` — read any book on
  the filesystem, including the flag; SHA-256
  `732845661b7febdf3229669ac39c64ddf55c8a074d0619c1307b26dbece7bb01`.
- **Vulnerable source:** `2025/pwn/library/library.c` — SHA-256
  `13ff9b0188f17698232a2c6b4261f9379b7f9e235ea1d0447a842688b9880156`.
  - Lines 97–103 read a declared review length `len`, validate
    `0 <= len <= 0x10000`, and allocate `book->review = malloc(len)`.
  - Line 105 executes
    `book->review[read(0, book->review, len)] = 0;`.
- **Organizer solver:** `2025/pwn/library/solve.py` — SHA-256
  `f7c49e753f8646325aae72e0043789174e9f689cb87984aad6ccb1a32e2e5249`.
  - Helper `add(bid, sz, data)` (lines 39–43) chooses declared length `sz` and
    sends `data`.
  - Line 76 calls `add(b0, 0x38, b"A"*0x30 + p64(0x1a0))`, sending exactly
    `0x38` bytes for a `0x38`-capacity review and therefore placing the
    terminating NUL at index `0x38`, one past the allocated capacity.

### Security rule and violating behavior

A destination buffer declared with capacity `len` may be written at indices
`0 <= i < len`. A bounded input operation may return any count `n <= len`;
placing a terminator at index `n` is legal only when `n < len` (or the logical
capacity must include the terminator slot). On a full-capacity input, `read`
returns `len`, and line 105 unconditionally stores `0` at `review[len]`. This
is an off-by-one boundary-condition write past the declared destination
capacity (CWE-787).

### Why it fits Rattle

- The bug is a single loop-free boundary operation after a bounded copy. Its
  abstract model needs no handwritten loop invariant: an unrolled copy over
  fixed arrays followed by a store at the copy count preserves the exact
  mechanism.
- Physical storage and logical capacity can be explicit: caller storage is a
  fixed `[u32; 16]`, the declared destination is `[0, dst_words)` with
  `dst_words <= 8`, and `[dst_words, 16)` are observable guard words.
- The vulnerable store is at `storage[count]` where
  `count = min(input_len, dst_words) <= 8 < 16`, so it remains within Rattle's
  built-in physical array bounds.
- The model normalizes bytes to `u32` words (one source byte becomes one
  modeled word). This changes representation only; it preserves the
  capacity/terminator boundary condition and avoids stack/heap-layout claims.
- The organizer solver independently corroborates full-capacity input as the
  trigger. The safe control is the minimal semantic guard: emit the terminator
  only when `count < dst_words`.
- The mechanism is materially different from Experiment 007R's unconditional
  store at the declared capacity: here the index is the return count of a
  bounded copy, the terminator is normally in-bounds for short inputs, and the
  guard write occurs only when the copy saturates the declared capacity.

## Evaluated exclusions

### Google CTF 2021 quals — `Compression`

- Repository `google/google-ctf`, pinned commit
  `af01b5b3d4a2878762f07eac9b1cf502468b2933`, Apache-2.0.
- Verified source `2021/quals/pwn-compression/challenge/compress.c` (SHA-256
  `52276837646798a2c9562995961b2059fd1f2a047caf7b5e31ad6881e7d884f6`) has an
  unchecked repetition loop at lines 155–158 writing
  `dst[dst_pos] = dst[dst_pos - delta]`, and caller capacity 4000 inside
  physical `dst[4096]` (lines 209, 245). Metadata and solver hashes matched
  the research shortlist.
- **Exclusion:** qualified vulnerability, but faithful decompression requires
  unrolling a variable token-stream parser and nested repetition loop across a
  4096-byte physical array. A fixed token snippet would model one exploit
  pattern rather than the documented program behavior, and handwritten loop
  invariants would add a major non-transfer research variable. Kept as backup
  only if the selected target fails representation.

### Google CTF 2024 quals — `knife`

- Repository `google/google-ctf`, pinned commit
  `af01b5b3d4a2878762f07eac9b1cf502468b2933`, Apache-2.0.
- Verified source `2024/quals/pwn-knife/challenge/chal.c` (SHA-256
  `94cf128af286ba33cfcda16b65ea5afe274b760cb3a5fe8314cb862eedb7941c`)
  has `COUNT == 6`, a scan loop, and `encodings[i] = ptr` at line 206 where
  `i` can be `6` after the loop (coordinator comment at lines 199–200).
- **Exclusion:** genuine loop-bound off-by-one, but the capacity is a
  compile-time member-array size inside a larger pointer cache, not a declared
  runtime destination capacity. Faithful modeling would also need pointer
  identity/tag abstractions and cache-entry state, making it a less direct
  transfer of the caller-declared-capacity schema.

### SunshineCTF 2022 — `ChessFEN`

- Repository `SunshineCTF/SunshineCTF-2022-Public`, pinned commit
  `200f9fa95799d0bbc7339221d9c632d8d890f7f2`, MIT.
- Verified `Pwn/ChessFEN/fen.c` (SHA-256
  `b6cd4ff67445606bc41b4a27b021a21d3d76ec395ef74dc27e313c163b7492be`)
  has `ChessPiece board[64]` and a parser loop at line 350 checking only the
  lower bound (`while(cur >= game->state.board)`), with pointer updates at
  lines 377/394 and documented writes into adjacent `hasHaxx` state.
- **Exclusion:** requires modeling an interactive game, byte-level pointer
  offsets, and a larger parser loop. Modeling one short FEN sequence would
  freeze an exploit token order rather than a clean capacity helper, raising
  model-drift risk.

### Other reviewed candidates

- **SunshineCTF 2024 `FlagShop`** and **MagpieCTF 2023 `No Password Here`**:
  unbounded `scanf("%s")` stack overflows; the write originates in libc and
  depends on adjacent stack layout, so they are weaker declared-capacity
  destination models.
- **LA CTF 2025 `state-change`**: `fgets` length mismatch, but documented
  exploit centers on stack pivot/ROP frame layout; not a clean logical-capacity
  boundary helper.
- **LA CTF 2024 `heapsort`** and **SunshineCTF 2023 `RobotAssemblyLine`**:
  heap-layout/UAF/allocator bugs rather than a single caller-destination
  capacity store.

## Selection disposition

`library` passes the public-source, pinned-commit, license, documented-rule,
organizer-solution, Rattle-representability, and distinct-mechanism gates. It
is selected; no substitute or fallback challenge is needed unless the frozen
model fails the safe-control preflight.
