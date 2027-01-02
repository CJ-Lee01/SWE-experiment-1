# Implementation notes — Experiment 011

## Implemented branches

1. `value == NULL` or empty string (`value[0] == '\0'`): return `0`.
2. `client->kind == EXP011_CLIENT_SERVER`: return `1` immediately, ignoring
   capability flags and length.
3. `client->kind == EXP011_CLIENT_LOCAL` with either `supports_label == 0` or
   `supports_batch == 0`: return `0`.
4. All remaining cases (`LOCAL` with both flags set, or `OTHER` with any flags):
   return `1` when `strlen(value) <= 64`, otherwise `0`.

## Assumptions within the legal domain

- `client` is non-NULL and points to a valid `struct exp011_client`; `kind` is
  one of the three enumerators and both capability flags are `0` or `1`.
- `value` is either `NULL` or a NUL-terminated byte string of at most 65 bytes;
  bytes are not filtered or interpreted beyond the initial empty check and
  `strlen`.
- Only `NULL` and empty input are checked before the server branch, matching
  the brief's ordering.

## Compile concerns

- Standard C11; includes `<string.h>` for `strlen` and
  `"exp011_interface.h"` for the frozen types and prototype.
- No allocation, I/O, recursion, or helpers beyond `strlen`.
