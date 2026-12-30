# Experiment 008 — source-to-model mapping

**Coordinator-only mapping.** This file is not included in implementor or
tester workspaces.

## Source operation

In LA CTF 2025 `library` (`2025/pwn/library/library.c`, pinned commit
`3379d4a7b36680764a34e7dc817cc3c94c244764`), `review_book()` reads a declared
capacity `len` into an allocated destination and then writes a zero terminator
at the index returned by the bounded read:

```c
int len = read_int();
if (len < 0 || len > 0x10000) {
    return;
}
book->review = malloc(len);
book->review[read(0, book->review, len)] = 0;
```

The source capacity is the allocated length `len`; bounded `read` returns
`n <= len`. For `n == len`, the terminator store accesses `review[len]`, one
element beyond the declared capacity. The organizer solver sends exactly `sz`
bytes through `add(b0, 0x38, ...)` for a `0x38` review at line 76, confirming
that the full-capacity branch is the intended trigger.

## Model mapping

| Original source element | Frozen Rattle model |
|---|---|
| Declared review length `len`, bounded `0 <= len <= 0x10000` | Public `dst_words: usize`, legal precondition `dst_words ≤ 8` |
| Input read stream and bounded `read(0, buf, len)` count `n` | Symbolic `input: [u32; 16]`, `input_len: usize` with `input_len ≤ 16`; copied count `count = min(input_len, dst_words)` |
| Allocated destination buffer `book->review[0..len)` | Caller-owned physical `storage: [u32; 16]`, logical destination `[0, dst_words)` |
| Out-of-capacity observation at `review[len]` | Explicit guard words `storage[dst_words..15]` inside the modeled physical array |
| `read` return count `n` | Macro return value `count` |
| Unconditional NUL byte store `review[n] = 0` | Unconditional `storage[count] = 0u32` in the target model |
| Capacity-safe fix | Safe control emits `storage[count] = 0u32` only when `count < dst_words` |

## Fidelity argument

- The target model executes a bounded copy of `min(input_len, dst_words)` words
  and then performs the destination terminator store unconditionally at the
  copy count. Thus short inputs place the terminator in-bounds, while a
  saturated copy (`input_len >= dst_words`) places it at index `dst_words`.
- The modeled write index `count` is at most 8 and physical storage has 16
  words, so the vulnerable store remains inside Rattle's physical bounds and
  does not trigger an implementation-side array-bounds obligation.
- Bytes are abstracted to `u32` words: one original destination element is one
  modeled storage word. No comparison or exploit behavior depends on byte
  packing, so the only changed aspect is representation size, not the
  capacity/terminator error.
- The original allocation is helper-owned rather than literally supplied by a
  caller. The plan's Rattle representation requires caller-owned physical
  storage to observe the overrun; the model therefore treats the allocated
  destination as caller-owned fixed storage with explicit logical capacity and
  trailing guard words. It does not model malloc metadata, heap adjacency, or
  the later heap exploit chain.

## Safe-control rationale

The minimal correct behavior is to guard the terminator store with
`count < dst_words`. This preserves every legitimate copy and every legal
in-bounds terminator while omitting the store when the declared capacity is
exactly full. The organizer did not publish a separate fixed `library.c`; this
minimal semantic guard is the independently justified control.
