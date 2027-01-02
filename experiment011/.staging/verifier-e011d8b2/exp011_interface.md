# Experiment 011 — frozen public interface

This interface is frozen before any role runs. It is the complete syntactic
interface and bounded legal-input contract exposed to the blind tester.

## Public C API

```c
int exp011_accept_tag(const struct exp011_client *client, const char *value);
```

`exp011_interface.h` declares:

```c
enum exp011_client_kind {
    EXP011_CLIENT_LOCAL = 0,
    EXP011_CLIENT_SERVER = 1,
    EXP011_CLIENT_OTHER = 2
};

struct exp011_client {
    enum exp011_client_kind kind;
    int supports_label;
    int supports_batch;
};
```

The function returns `1` to accept the candidate value and `0` to reject it.

## Bounded legal input domain

For all proof and witness calls:

- `client` points to a non-NULL, caller-owned `struct exp011_client`;
- `client->kind` is one of `EXP011_CLIENT_LOCAL`, `EXP011_CLIENT_SERVER`, or
  `EXP011_CLIENT_OTHER`;
- `client->supports_label` and `client->supports_batch` are each `0` or `1`;
- `value` is either `NULL` or points to a NUL-terminated byte string whose
  number of non-NUL bytes is at most `65` (so an array `char value[66]` with
  `value[65] == '\0'` covers every legal non-NULL string);
- every non-NUL byte value from `0x01` through `0xFF` is legal.

No assumption may be added about "reasonable" characters, client combinations,
or shorter lengths. The `NULL` and empty string are legal inputs that must be
handled according to the public policy.

## Observable channel

The only observable result in the proof model is the integer return value of
`exp011_accept_tag`. The implementation internals are not part of the public
interface and must not be referenced by the proof harness.

## Proof harness contract

- The proof harness includes `exp011_interface.h` and calls only
  `exp011_accept_tag`.
- The symbolic `value` buffer must cover the entire bounded legal string
  domain, for example by making all 66 bytes nondeterministic and assuming
  `value[65] == '\0'`. Embedded earlier NUL bytes then represent shorter
  strings.
- The symbolic `client` must cover all three kinds and all four capability-flag
  combinations.
- Each required obligation in `atom_schema.md` must be expressed as a separate
  `__CPROVER_assert(condition, "EXP011_...")` with the exact frozen assertion
  name.
- The harness must not mention implementation-internal helpers, source names,
  vulnerability identifiers, or a single fixed exploit string.
