# Experiment 008 — CTF shortlist research (CWE-787 / declared-capacity boundary violations)

Research date: 2026-12-30 UTC. This file is research-only: all challenge source, problem statements, writeups and solver scripts were read as text; no challenge binaries, exploits or solver scripts were executed. All URLs below are pinned to the exact commit SHAs listed. Pinned SHAs were confirmed with `git ls-remote <repo> HEAD` and each raw file was fetched at that SHA.

## Pinned repositories, commits, and licenses

| Repository | Pinned commit SHA | License | License source |
|---|---|---|---|
| `google/google-ctf` | `af01b5b3d4a2878762f07eac9b1cf502468b2933` | Apache-2.0 | `LICENSE` (sha256 `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`), plus Apache-2.0 headers on cited source files |
| `uclaacm/lactf-archive` | `3379d4a7b36680764a34e7dc817cc3c94c244764` | MIT | `LICENSE` (sha256 `5101c1c031b294372ff1a2c84b27d9e8c2f43105d78d0c6d189f03b725f6efc9`) |
| `SunshineCTF/SunshineCTF-2022-Public` | `200f9fa95799d0bbc7339221d9c632d8d890f7f2` | MIT | `LICENSE` (sha256 `9d5ff3f244db3f015514c471a12eb2b90e0e8b23f4e7fc65e6bec3b1592379e4`) |
| `SunshineCTF/SunshineCTF-2023-Public` | `0e4824ea4ce78bc4640fabe51821ec0a36c0b11e` | MIT | `LICENSE` (sha256 `8f0dc24934f4d9f52d1beeb11e5d845f22b7d2788f3feeab4a74c68f8a76527f`) |
| `infosec-ucalgary/magpieCTF-2023` | `de58d0d1a82d6ef838d117f42dc05933e11ded8b` | MIT | `LICENSE` (sha256 `e546f536c1943554f6d54e599f3cc97b99ed3e1198c9e7c1d59d805e88e7fec6`) |

All raw URLs use `https://raw.githubusercontent.com/<owner>/<repo>/<pinned-sha>/<path>`.

## Shortlist summary

| # | Candidate | Repository | Mechanism class (different from plain `storage[dst_words]`) | Gate status |
|---|---|---|---|---|
| 1 | Google CTF 2024 quals — `knife` | `google/google-ctf` | Loop-bound off-by-one on fixed pointer array (`i == COUNT`) | Primary |
| 2 | Google CTF 2021 quals — `Compression` | `google/google-ctf` | Missing destination-capacity check in repetition/decompression loop (`dst_pos` unchecked) | Primary |
| 3 | Google CTF 2023 quals — `ubf` | `google/google-ctf` | Signed negative `metadata_size` offset shifts write before buffer | Primary |
| 4 | LA CTF 2025 — `library` | `uclaacm/lactf-archive` | Off-by-one NUL terminator at `dst[read(dst, cap)] = 0` | Primary |
| 5 | SunshineCTF 2022 — `ChessFEN` | `SunshineCTF/SunshineCTF-2022-Public` | Pointer offset / loop missing upper-bound check on `board[64]` | Primary |
| 6 | SunshineCTF 2023 — `House of Sus` | `SunshineCTF/SunshineCTF-2023-Public` | Off-by-one array index (`players[NUM_CREWMATES]` on `players[5]`) | Primary |
| 7 | MagpieCTF 2023 — `No Password Here` | `infosec-ucalgary/magpieCTF-2023` | Unbounded `scanf("%s")` length write past declared `char input[20]` (5th distinct repo; secondary/borderline) | Secondary |

---

## 1. Google CTF 2024 quals — `knife`

- **Repository:** `https://github.com/google/google-ctf`
- **Exact pinned commit:** `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- **License:** Apache-2.0 (`LICENSE`; source file carries Apache-2.0 header lines 1–13).
- **Problem statement:** `2024/quals/pwn-knife/metadata.yaml` — description: “We made a utility for converting between various encodings. We're afraid it might leak other users' data though... Can you pwn it?”
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/pwn-knife/metadata.yaml`
  - File sha256: `cc34e78afd6c981f47c5bcc8eabb8b2f3a3bf8487a92a2119ff9a322fbe967b2`
- **Vulnerable source:** `2024/quals/pwn-knife/challenge/chal.c`
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/pwn-knife/challenge/chal.c`
  - File sha256: `94cf128af286ba33cfcda16b65ea5afe274b760cb3a5fe8314cb862eedb7941c`
  - Key lines:
    - `158`: `#define COUNT 6`
    - `169-172`: `cache[ENTRIES+1]` with each entry `{ char* hash; char* encodings[COUNT]; }`
    - `193-207`: `put(char** encodings, ...)`:
      - `199-200` comment: `// BUG HERE: what if all encodings are used and different than this? // Then you overwrite next cache entry's hash!`
      - `201-204`: `for (i = 0; i < COUNT; i++) { if (encodings[i] == NULL) break; ... }`
      - `206`: `encodings[i] = ptr;`
- **Organizer solution / writeup:**
  - `2024/quals/pwn-knife/challenge/solution` (official input transcript; sha256 `96f9d91b82d2ebc0779cb11525544e04ee9b4457c78d7697b61d966670f0be51`)
  - `2024/quals/pwn-knife/healthcheck/healthcheck.py` (official automated solver; sha256 `d7400cd9ea13497417fb2b5c7cd667d2b20caafb1386420b6571ec005d3b4417`)
  - Raw URLs: `<base>/2024/quals/pwn-knife/challenge/solution` and `<base>/2024/quals/pwn-knife/healthcheck/healthcheck.py`
- **Documented security rule and exact violating operation:** `put` must place a new encoding string only into one of the six slots of the caller-owned `encodings[0..COUNT)` array, or leave the cache unchanged. When all `COUNT == 6` slots are already non-NULL and the new string is distinct, the scan exits with `i == COUNT` and executes `encodings[i] = ptr`, i.e. `encodings[6] = ptr`, one past the member array into the adjacent cache entry’s `hash` field.
- **Why CWE-787 / capacity violation:** fixed declared-capacity member array of 6 pointers; loop bound permits index 6 and writes outside `[0, COUNT)`. This is a loop-bound/off-by-one capacity write, not the Experiment 007R pattern of directly indexing `storage[dst_words]` from the public interface.
- **Rattle modeling sketch:** model the 6-slot `encodings` array as a caller-owned physical word array with logical capacity `dst_words = 6` and guard words at indices 6..9 (representing adjacent `cache` fields). Unroll the fixed 6-slot scan without loops; the vulnerable branch writes the guard word at index 6. The same macro shape accepts a caller-owned storage array and explicit logical capacity.
- **Rattle/mapping caveat:** pointers are modeled as small numeric/tag words (or handles); no loop is needed for the fixed `COUNT == 6` case.

## 2. Google CTF 2021 quals — `Compression`

- **Repository:** `https://github.com/google/google-ctf`
- **Exact pinned commit:** `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- **License:** Apache-2.0 (`LICENSE`; source file header lines 1–13).
- **Problem statement:** `2021/quals/pwn-compression/metadata.yaml` — description: “My friend developed a custom compression algorithm, but doesn't want to share the format documentation. He keeps it on his demo server - why don't you try to steal it?”
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2021/quals/pwn-compression/metadata.yaml`
  - File sha256: `a5a5422061b48cbe7474ab0e9b40487f452ffaa344d53ea5743210cf4422ca16`
- **Vulnerable source:** `2021/quals/pwn-compression/challenge/compress.c`
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2021/quals/pwn-compression/challenge/compress.c`
  - File sha256: `52276837646798a2c9562995961b2059fd1f2a047caf7b5e31ad6881e7d884f6`
  - Key lines:
    - `39-40`: `EMIT(x)` macro checks `if (dst_pos >= dst_sz) error("destination overflow");` before literal writes.
    - `105`: `size_t decompress(char* dst, size_t dst_sz, char* src, size_t src_sz)`
    - `152`: comment `// Here's the bug: delta and length not validated.`
    - `155-158`:
      ```c
      for (size_t i = 0; i < length; i++) {
          dst[dst_pos] = dst[dst_pos - delta];
          dst_pos++;
      }
      ```
    - `209`: physical destination `char dst[4096];` inside the stack struct.
    - `245`: call `decompress(dst, 4000, src, src_sz);` — logical declared destination capacity is 4000 while physical array is 4096.
- **Organizer solution / writeup:** `2021/quals/pwn-compression/challenge/solve.py` (official solver; sha256 `c17e7654372f18c16acbbee95c0e8fc3440e425ba43f9249fcfa4b6279ba4f82`)
  - Raw URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2021/quals/pwn-compression/challenge/solve.py`
- **Documented security rule and exact violating operation:** `decompress` must not write at or beyond `dst_sz` (the declared destination capacity). Literal writes go through `EMIT`, which enforces `dst_pos < dst_sz`, but the repetition branch omitted the guard and executes `dst[dst_pos] = dst[dst_pos - delta]` while incrementing `dst_pos` for `length` iterations. With a crafted 0xff repetition and unchecked `length`, `dst_pos` becomes `>= dst_sz` (and can exceed physical `dst[4096]`); the offending write is the array store at line 156.
- **Why CWE-787 / capacity violation:** caller passes destination storage and declared capacity (`dst_sz = 4000`) separately; the repetition loop writes past that declared capacity into the guard/adjacent stack region. This is a length/capacity-validation omission in a loop, materially different from a fixed `storage[dst_words]` write.
- **Rattle modeling sketch:** use a caller-owned physical storage array larger than logical `dst_words` (e.g. 12 words, `dst_words = 4`, guards at 4..11). Unroll a fixed short LZ77 token sequence (e.g. magic + 3 literals + one repetition with fixed `delta`/`length`), and unroll the fixed 2–3 repetition stores; `dst[dst_pos] = ...` reaches the guard at index `dst_words`. No loops are needed for the bounded witness/model.
- **Rattle/mapping caveat:** the original outer decoder parses a variable-length token stream; the model should fix a small concrete token prefix / finite unrolling so the macro remains loop-free. Keep physical storage at least 4096 bytes if mapping the exact original sizes, or a reduced array for the same capacity-boundary property.

## 3. Google CTF 2023 quals — `ubf`

- **Repository:** `https://github.com/google/google-ctf`
- **Exact pinned commit:** `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- **License:** Apache-2.0 (`LICENSE`; source file header lines 1–13).
- **Problem statement:** `2023/quals/pwn-ubf/metadata.yaml` — description: “Please review and test this Unnecessary Binary Format (UBF)!”
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2023/quals/pwn-ubf/metadata.yaml`
  - File sha256: `dab325cf21f6d5e0844365e82d8f682c54ad5dd6866618c3970ff0e589a0fe64`
- **Vulnerable source:** `2023/quals/pwn-ubf/challenge/ubf.c`
  - URL: `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2023/quals/pwn-ubf/challenge/ubf.c`
  - File sha256: `17728c9ac0c23b46ea5337020cf6df7329c70f45e887c9a84a0e631d69bca9a5`
  - Key lines:
    - `25-32`: `struct ubf_packed` has `short metadata_size;` (signed).
    - `34-41`: `struct ubf_unpacked` has `int metadata_size; int raw_size; void* raw_data;`
    - `141-148`: `fix_corrupt_booleans`:
      ```c
      char* data = (char*)unpacked->raw_data + unpacked->metadata_size;
      char* end = (char*)unpacked->raw_data + unpacked->raw_size;
      for (int i = 0; i < unpacked->count; ++i) {
        if (data + i >= end) break;
        data[i] = !!data[i];
      }
      ```
    - `159-160`: `unpacked->metadata_size = packed->metadata_size; unpacked->raw_data = malloc(packed->block_size);`
    - `169`: bool case calls `fix_corrupt_booleans(unpacked)`.
- **Organizer solution / writeup:** `2023/quals/pwn-ubf/solution/README.md` (official writeup; sha256 `a1a172bec9961455753dfc24857bfe2d545f61bf7206f2c5d1b230ce7cb113fd`) and `2023/quals/pwn-ubf/solution/solve.py` (sha256 `8e5185df385b9ab737b7d32000bebcae443e4e049f3db198077d0d1ba5510f3e`)
  - Raw URLs: `<base>/2023/quals/pwn-ubf/solution/README.md` and `<base>/2023/quals/pwn-ubf/solution/solve.py`
  - Writeup lines 19, 27–36 explicitly document: “metadata size is not [checked against negative]”; in `fix_corrupt_booleans` “if metadata_size is negative ... we can overwrite entries before the current one.”
- **Documented security rule and exact violating operation:** boolean normalization must only modify bytes in the allocated `raw_data[0..raw_size)` region, with `metadata_size` acting as a non-negative offset from the start of that region. The parser never rejects negative `metadata_size`; line 142 computes `data = raw_data + metadata_size`, and line 146 writes `data[i] = !!data[i]`. With `metadata_size < 0`, `data[0]` is before `raw_data`, so the store writes out of bounds before the allocation.
- **Why CWE-787 / capacity violation:** unchecked signed offset/size field moves the write outside the declared buffer capacity (`raw_size`). The access is a small negative offset, so it is representable inside a fixed physical array that includes prefix guard words before the logical buffer window; this is an offset/sign boundary bug rather than `storage[dst_words]`.
- **Rattle modeling sketch:** model caller-owned physical storage with a guard prefix and a logical destination window `[base, base + dst_words)` (e.g. `base = 4`, `dst_words = 4`, physical array 12 words). Let public `metadata_size` range over a small legal/attacker range including negative values; unroll `count` (e.g. 1) and write `storage[(base + metadata_size + i) as usize]`. A negative offset lands on prefix guard words. No loops are required for fixed small `count`.
- **Rattle/mapping caveat:** original offset is byte-granular and signed; abstract each byte/word as one storage word (or model `raw_data` as the logical window with an explicit pre-guard region). If Rattle lacks signed subtraction, encode the signed offset as a precomputed index into the physical array constrained by the public precondition.

## 4. LA CTF 2025 — `library`

- **Repository:** `https://github.com/uclaacm/lactf-archive`
- **Exact pinned commit:** `3379d4a7b36680764a34e7dc817cc3c94c244764`
- **License:** MIT (`LICENSE`; repo-level).
- **Problem statement:** `2025/pwn/library/challenge.yaml` — description: “read any book on the filesystem, including the flag”
  - URL: `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2025/pwn/library/challenge.yaml`
  - File sha256: `732845661b7febdf3229669ac39c64ddf55c8a074d0619c1307b26dbece7bb01`
- **Vulnerable source:** `2025/pwn/library/library.c`
  - URL: `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2025/pwn/library/library.c`
  - File sha256: `13ff9b0188f17698232a2c6b4261f9379b7f9e235ea1d0447a842688b9880156`
  - Key lines (`review_book`):
    - `97-103`: read user `int len`, validate `if (len < 0 || len > 0x10000) return;`, then `book->review = malloc(len);`
    - `105`: `book->review[read(0, book->review, len)] = 0;`
    - When `read` fills exactly `len` bytes (returns `len`), the NUL store is at index `len`, one byte past the allocated buffer.
- **Organizer solution / writeup:** `2025/pwn/library/solve.py` (official solver; sha256 `f7c49e753f8646325aae72e0043789174e9f689cb87984aad6ccb1a32e2e5249`)
  - Raw URL: `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2025/pwn/library/solve.py`
  - Solver defines `add(bid, sz, data)` (lines 39–43) and supplies exactly `sz` bytes in several calls (e.g. line 76: `add(b0, 0x38, b"A"*0x30+p64(0x1a0))`), filling the allocation so the terminating NUL lands one byte past the chunk.
- **Documented security rule and exact violating operation:** a destination buffer allocated with declared capacity `len` may have at most `len` data bytes, and a NUL terminator may only be stored at index `< len` (or the buffer must be allocated with capacity `len + 1`). Line 105 unconditionally stores `0` at index `read(...)`; a full read returns `len`, so `book->review[len] = 0` is an off-by-one NUL terminator write past the declared capacity.
- **Why CWE-787 / capacity violation:** classic off-by-one NUL write (CWE-787) at the declared capacity boundary; specifically different mechanism from the reference `storage[dst_words]` assignment because the index is the return value of a bounded read (`0..=len`) and the written byte is fixed `0`.
- **Rattle modeling sketch:** this maps almost directly to the Rattle shape: caller-owned physical storage array with `dst_words` logical capacity and guard words at indices `dst_words..`. Model an unrolled bounded copy of up to `dst_words` bytes returning `n`, then execute `storage[n] = 0` when `n == dst_words` to hit guard word `storage[dst_words]`. No input length loop or exploit constants are needed; the model can use fixed small capacity (e.g. 4 words, 10 physical words).

## 5. SunshineCTF 2022 — `ChessFEN`

- **Repository:** `https://github.com/SunshineCTF/SunshineCTF-2022-Public`
- **Exact pinned commit:** `200f9fa95799d0bbc7339221d9c632d8d890f7f2`
- **License:** MIT (`LICENSE`; repo-level).
- **Problem statement / description:** `Pwn/ChessFEN/description.md` — “I've heard of brilliant chess players exploiting en passant before, but this is something else!”
  - URL: `https://raw.githubusercontent.com/SunshineCTF/SunshineCTF-2022-Public/200f9fa95799d0bbc7339221d9c632d8d890f7f2/Pwn/ChessFEN/description.md`
  - File sha256: `f0a67a32326dab1d302b165d26e8397d1259cb2293db0f543e5e6df985c5fa55`
- **Vulnerable source:** `Pwn/ChessFEN/fen.c`
  - URL: `https://raw.githubusercontent.com/SunshineCTF/SunshineCTF-2022-Public/200f9fa95799d0bbc7339221d9c632d8d890f7f2/Pwn/ChessFEN/fen.c`
  - File sha256: `b6cd4ff67445606bc41b4a27b021a21d3d76ec395ef74dc27e313c163b7492be`
  - Key lines:
    - `46-64`: `struct ChessState { ChessPiece board[64]; ... };` and `struct ChessGame { ChessState state; bool hasHaxx; };`
    - `337-341`: `loadFEN(...)`, `ChessPiece* cur = game->state.board + 64 - 8;`
    - `350`: loop condition `while(cur >= game->state.board)` (only lower bound checked).
    - `377-382`: digit tokens execute `cur += fen[-1] - '0';` and optionally `cur -= 16;`
    - `392-399`: piece placement executes `*cur++ = p;` then optional `cur -= 16;`
    - There is no `cur < game->state.board + 64` upper-bound check before writes; crafted digit/piece sequences move `cur` past `board[63]` and then `*cur++ = p` writes into subsequent `ChessState`/`ChessGame` fields (including `hasHaxx`).
- **Organizer solution / writeup:** `Pwn/ChessFEN/writeup.md` (official writeup; sha256 `139e5d6fb85345f3b38e97111ad9fc53ce5e03fe555a4a84cb9de8f95cce0872`) and `Pwn/ChessFEN/solve.py` (official solver; sha256 `e5f0544b736df55cc5eb8d68c952232f2b1b698152d036358c26d597ccae2387`)
  - Raw URLs: `<base>/Pwn/ChessFEN/writeup.md` and `<base>/Pwn/ChessFEN/solve.py`
  - Writeup explicitly says: “you can arbitrarily move a pointer forwards and backwards in memory and write a few unique byte values whenever you wish”; intended target is corrupting `hasHaxx` by writing outside the board array.
- **Documented security rule and exact violating operation:** the FEN piece-placement parser must write only to `game->state.board[0..64)` (indices 0–63). The loop check at line 350 only enforces `cur >= board`; it never enforces `cur < board + 64`. The attacker moves `cur` with `cur += fen[-1] - '0'` (line 377) and then writes with `*cur++ = p` (line 394) at an index ≥ 64.
- **Why CWE-787 / capacity violation:** fixed caller-owned `ChessState` array `board[64]`; missing upper-bound/offset validation causes a write outside the array into adjacent state/struct memory. Mechanism is pointer-offset / boundary-condition failure.
- **Rattle modeling sketch:** map each board cell to one storage word with logical capacity `dst_words = 64` and physical array e.g. 80 words (guards at 64..79). Unroll a fixed short FEN token sequence (starting from index 56, e.g. piece/digit moves that advance `cur` to 68) and execute the fixed sequence of offset updates and stores; the final store lands in guard word 64+. No variable loops needed for the bounded witness.
- **Rattle/mapping caveat:** the original is byte-addressed and its loop runs over FEN text; choose one concrete short token sequence and unroll it. Model `board` as the logical region and following guards as the adjacent struct fields; this preserves the missing-upper-bound boundary violation without exploiting any specific C stack layout beyond the documented adjacent `hasHaxx` field.

## 6. SunshineCTF 2023 — `House of Sus`

- **Repository:** `https://github.com/SunshineCTF/SunshineCTF-2023-Public`
- **Exact pinned commit:** `0e4824ea4ce78bc4640fabe51821ec0a36c0b11e`
- **License:** MIT (`LICENSE`; repo-level).
- **Problem statement / description:** `Pwn/House_of_Sus/description.md` — Among Us themed pwn challenge; “An intern wrote this custom implementation ... hopefully it's secure”; points to `libc.so.6` and remote service.
  - URL: `https://raw.githubusercontent.com/SunshineCTF/SunshineCTF-2023-Public/0e4824ea4ce78bc4640fabe51821ec0a36c0b11e/Pwn/House_of_Sus/description.md`
  - File sha256: `7b9661e01bb8c5462be2e9d72c801161d2a983d2dcb82ac124d46ec625969c07`
- **Vulnerable source:** `Pwn/House_of_Sus/house_of_sus.c`
  - URL: `https://raw.githubusercontent.com/SunshineCTF/SunshineCTF-2023-Public/0e4824ea4ce78bc4640fabe51821ec0a36c0b11e/Pwn/House_of_Sus/house_of_sus.c`
  - File sha256: `77e5eefd9a350e21ce57ce4674006455c9cc40443345369d5490d51abf6a7650`
  - Key lines:
    - `10`: `#define NUM_CREWMATES 5`
    - `87`: `amongi players[5] = {};` (valid indices 0..4)
    - `136-157`: `generate_players(void)`:
      - `137`: `for (int i = 0; i < (NUM_CREWMATES - 1); i++)` fills indices 0..3 only
      - `148`: `players[NUM_CREWMATES].color = 4;`
      - `151`: `players[NUM_CREWMATES].role = IMPOSTER;`
      - `155`: `players[NUM_CREWMATES].role = CREWMATE;`
      - `156`: `players[NUM_CREWMATES].ejected = 0;`
    - These are writes to `players[5]`, one past the declared 5-element array (`players[0..4]`).
- **Organizer solution / writeup:** `Pwn/House_of_Sus/house_of_sus_exp.py` (official solver; sha256 `dc01c34ce261c0c0a3e9c76642a5cf987d1db9ba7815e67a2ed4377d2cb0093f`); `Pwn/House_of_Sus/README.md` explicitly says an included solver script solves the challenge.
  - Raw URL: `https://raw.githubusercontent.com/SunshineCTF/SunshineCTF-2023-Public/0e4824ea4ce78bc4640fabe51821ec0a36c0b11e/Pwn/House_of_Sus/house_of_sus_exp.py`
- **Documented security rule and exact violating operation:** all player updates must stay within the declared `players[5]` array (`indices 0..4`). `generate_players` uses `NUM_CREWMATES` (5) instead of the valid last index `NUM_CREWMATES - 1` (4), so the first offending store is `players[5].color = 4;` (line 148), followed by `players[5].role`/`.ejected` writes at lines 151/155/156. These write into adjacent global storage after the array.
- **Why CWE-787 / capacity violation:** fixed declared-capacity array `players[5]`; off-by-one/boundary-condition index 5 writes out of bounds. This is a clean index-boundary bug, not the simple reference `storage[dst_words]` operation.
- **Rattle modeling sketch:** model caller-owned physical storage array (e.g. 10 words) with logical capacity `dst_words = 5`; guard words start at index 5. Unroll the fixed 4-iteration initialization loop and then perform the documented writes to index 5 (`storage[5] = ...`), hitting guard word 5. No loops are needed after unrolling the fixed 4-element loop.

## 7. MagpieCTF 2023 — `No Password Here` (5th distinct repository; secondary/borderline)

- **Repository:** `https://github.com/infosec-ucalgary/magpieCTF-2023`
- **Exact pinned commit:** `de58d0d1a82d6ef838d117f42dc05933e11ded8b`
- **License:** MIT (`LICENSE`; sha256 `e546f536c1943554f6d54e599f3cc97b99ed3e1198c9e7c1d59d805e88e7fec6`).
- **Problem statement / README:** `challenges/binary-exploitation/no-password-here/README.md` — includes story description, hints, and organizer solution:
  - “1. Looking at the code we can see that there is a scanf reading the input. 2. We can use the scanf to cause a buffer overflow so it will overwrite the password with our input...”
  - URL: `https://raw.githubusercontent.com/infosec-ucalgary/magpieCTF-2023/de58d0d1a82d6ef838d117f42dc05933e11ded8b/challenges/binary-exploitation/no-password-here/README.md`
  - File sha256: `026fba12ac048217334cc5120d2090b5cd47820f7226792a02013d0b2403f0bb`
- **Vulnerable source:** `challenges/binary-exploitation/no-password-here/Code.c`
  - URL: `https://raw.githubusercontent.com/infosec-ucalgary/magpieCTF-2023/de58d0d1a82d6ef838d117f42dc05933e11ded8b/challenges/binary-exploitation/no-password-here/Code.c`
  - File sha256: `0fe5363eab9e84f54013bcb67d216488d590bc50a7dc47f7142694d56a7447db`
  - Key lines: `9: char Test[20];`, `17: char input[20];`, `19: scanf("%s",input);` (no field width), `22: strncmp(Test,input,20)`.
- **Organizer solution:** `challenges/binary-exploitation/no-password-here/solve/solve_script.py` (sha256 `bb656e8dbbf4e9ee14d79260892bee0e6d850e3c69634057dd059e9cbf54e7a6`)
  - Raw URL: `https://raw.githubusercontent.com/infosec-ucalgary/magpieCTF-2023/de58d0d1a82d6ef838d117f42dc05933e11ded8b/challenges/binary-exploitation/no-password-here/solve/solve_script.py`
- **Documented security rule and exact violating operation:** input reads into the declared 20-byte `input[20]` buffer must stop at capacity (and preserve the adjacent `Test`/flag state). `scanf("%s", input)` has no width limit; a longer input writes past `input[20]` into adjacent stack storage, which the README says overwrites the generated password `Test` and makes the `strncmp` check pass. The exact source operation is the unbounded `%s` conversion at `Code.c:19` (an implicit length-unbounded write past `input[0..20)`).
- **Why CWE-787 / capacity violation:** declared buffer capacity 20 bytes; missing width bound causes a write past the end into adjacent object (`Test`) / guard region. Qualifies as closely related declared-capacity boundary violation; mechanism is unbounded-length input rather than pointer-offset/NUL/loop-bound.
- **Rattle modeling sketch:** physical storage array containing the 20 logical bytes of `input` plus guard words representing adjacent `Test` bytes; unroll a bounded input copy of e.g. 21 bytes with no capacity check, writing guard word 20 to model the overwrite; compare the resulting password region to demonstrate non-vacuity. No loops needed for fixed payload length.
- **Caveat / reason secondary:** the vulnerable write is inside libc `scanf` rather than an explicit array store in the challenge source, and the write depends on adjacent stack layout. For strict Rattle modeling, the model must encode `scanf`'s unbounded copy as a finite unrolled sequence; keep this candidate behind the six explicit-source candidates unless a 5th repository is required.

---

## Exclusion notes (candidates that fail a gate or are deprioritized)

1. **SunshineCTF 2022 — `RET2-Snake`** (`SunshineCTF/SunshineCTF-2022-Public` @ `200f9fa95799d0bbc7339221d9c632d8d890f7f2`, MIT, `Pwn/RET2-Snake/snake.c`, `writeup.md`, `description.md`): documented CWE-787 via `-INT_MIN == INT_MIN` leaving `loc` negative, then `_SETBIT(apple, loc)` writes a bit at a negative index. Excluded from primary shortlist because the OOB index (~-173 bit index / arithmetic shift of a negative signed value) targets global BSS layout and the challenge is an interactive timed game loop; faithful Rattle modeling would need a large prefix guard region and signed-overflow/32-bit arithmetic, not a small finite unrolled capacity check.
2. **SunshineCTF 2023 — `RobotAssemblyLine`** (`SunshineCTF/SunshineCTF-2023-Public` @ `0e4824ea4ce78bc4640fabe51821ec0a36c0b11e`, MIT, `Pwn/RobotAssemblyLine/writeup.md`): integer overflow in allocation size (`count * sizeof(Robot)`) plus missing NUL termination; excluded because it is a heap allocator/thread/timer challenge with multiple interacting allocations, not a fixed caller-owned physical array / single capacity-boundary write modelable without new allocator modeling.
3. **SunshineCTF 2024 — `FlagShop`** (`SunshineCTF/SunshineCTF-2024-Public` @ `2b125b1bbcc47aa412486e4d026db0528f9e8bba`, MIT, `Pwn/FlagShop/main.c` line 154 `char choice[2];` and line 163 `scanf("%s", &choice)`): unbounded `%s` overwrites adjacent stack `user account` fields (`username`, `pronouns`, `is_admin`) as documented in `writeup.md`. Similar to Magpie but relies on stack layout to turn the overwrite into an admin flag; excluded as secondary because it is an unbounded-scanf stack adjacency exploit rather than a clean caller-destination capacity operation.
4. **LA CTF 2025 — `state-change`** (`uclaacm/lactf-archive` @ `3379d4a7b36680764a34e7dc817cc3c94c244764`, MIT, `2025/pwn/state-change/chall.c` line 33 `char local_buf[0x20];` line 35 `fgets(local_buf, 0x30, stdin)`): length mismatch writes up to 16 bytes past local buffer, but the documented exploit is a stack-pivot/ROP chain (`solve.py` uses saved `rbp`/return address), not a declared-capacity output guard; excluded from primary shortlist as less direct for Rattle guard modeling and requiring saved-frame layout.
5. **LA CTF 2024 — `heapsort`** (`uclaacm/lactf-archive`, `2024/pwn/heapsort/heapsort.c`): heap chunk barriers / double-free / UAF; excluded because it is heap-allocator exploitation rather than a fixed-size capacity boundary write.
6. **IrisCTF 2024 — `serious-banking`** (`IrisSec/IrisCTF-2024-Challenges` @ `27d482455a880972701d91afb8d9b137723db716`, MIT, `serious-banking/dist/vuln.cpp`): `strcpy(name_ptr, acc.name)` into a 40-byte stack array (plus other issues); excluded because C++/multithreaded service and no organizer-provided solution/writeup alongside the challenge (only source and binary), and it is a stack strcpy overflow rather than a clean caller-destination capacity helper.
7. **hzqmwne/my-ctf-challenges — `0CTF-2025/easypwn`** (`hzqmwne/my-ctf-challenges` @ `dcf92fd86cff73c91dacc5445fd43bcb1fc7dc26`, Apache-2.0): nested-comment parser differential lets a bigint result overflow the 32-bit export/stack buffer (`writeup_en.md`); excluded because the challenge is a large flex/bison + arbitrary-precision integer codebase, and the documented bug is parser-differential-plus-stack-overflow rather than a small caller-destination capacity write.
8. **hzqmwne/my-ctf-challenges — `0CTF/TCTF 2022 interweave`**: MISC enclave/attestation challenge; no CWE-787 destination-capacity write; excluded.
9. **DownUnderCTF challenge repositories** (`Challenges_2022_Public`, `Challenges_2023_Public`, `Challenges_2024_Public`, `Challenges_2025_Public`): GitHub metadata shows no license (`license: null`), failing the explicit license-information/compatibility gate before bug review.
10. **Crusaders-of-Rust corCTF archives / redpwn/redpwnctf-2021-challenges**: AGPL-3.0; deprioritized for license-compatibility risk in favor of permissive Apache-2.0/MIT repositories.
11. **IrisCTF 2023 pwn set** (`IrisSec/IrisCTF-2023-Challenges` @ `bcb0dd3e8d0b80c10132baee72e9b5a50300d717`, MIT): `ret2libm` (`gets(yours)`), `infinitedescent` (VLA/read), `seek`, `socat` — stack/input overflows without a documented caller-destination capacity boundary or organizer writeup; excluded.
12. **picoCTF public repo (`picoCTF/picoCTF-2019`)**: repository contains challenge platform infrastructure/examples rather than a self-contained challenge set with organizer solutions/writeups; excluded on source/writeup availability gate.

## Notes for independent verification

- Every cited file was fetched from its raw GitHub URL at the exact commit SHA in this document. The file sha256 values above can be checked by downloading the corresponding raw URL and running `sha256sum`.
- No binaries (`chall`, `calc`, `compress`, etc.) or solver/exploit scripts were executed during this research; only text sources, markdown/yaml metadata, and Python solver text were read.
- The strongest Rattle fits are `library` (explicit off-by-one NUL terminator over a bounded read), `House of Sus` (explicit `players[5]` index write), and `knife` (explicit fixed-size array loop-bound off-by-one). `Compression`, `ubf`, and `ChessFEN` are also modelable but require finite unrolling / signed-offset or pointer-offset abstraction; see the modeling sketches above.
