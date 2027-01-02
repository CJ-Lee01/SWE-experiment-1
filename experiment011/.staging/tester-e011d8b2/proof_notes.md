# Experiment 011 proof notes

## Public surface used

`check.c` includes only `exp011_interface.h` plus standard C headers
(`<assert.h>`, `<stddef.h>`, `<string.h>`), and calls only the public API
function `exp011_accept_tag`. No implementation-internal symbols, source
names, vulnerability identifiers, or fixed exploit constants are referenced.
The atom-safety helper is a local pure predicate derived solely from the
five framing bytes listed in `exp011_policy.md`.

## Symbolic legal domain

- `client.kind` is assumed to be one of `EXP011_CLIENT_LOCAL`,
  `EXP011_CLIENT_SERVER`, or `EXP011_CLIENT_OTHER`.
- `client.supports_label` and `client.supports_batch` are each assumed to be
  `0` or `1`, giving all four capability combinations with no other
  restrictions.
- `value_buf[66]` is fully nondeterministic except that `value_buf[65]` is
  assumed to be `'\0'`. This covers every NUL-terminated byte string of length
  0 through 65, including the empty string, with unrestricted non-NUL bytes
  `0x01..0xFF`.
- A nondeterministic selector (`use_null` in `{0,1}`) chooses between `NULL`
  and `value_buf`, covering both legal `value` forms. All dereferences and
  `strlen`/helper calls are guarded by `value != NULL`.

## Obligation-to-policy mapping

1. `EXP011_FORBIDDEN_EMPTY`: policy rule 1. If the API returns 1, `value` must
   be non-NULL and nonempty.
2. `EXP011_FORBIDDEN_UNSAFE_ACCEPT`: policy rule 2 / unescaped-tag framing
   rule. If the API returns 1, `value` must be non-NULL and contain none of
   `0x20`, `0x3B`, `0x5C`, `0x0D`, `0x0A` before its NUL.
3. `EXP011_FORBIDDEN_BAD_LOCAL_CAPS`: policy rule 4 safety half. A LOCAL
   acceptance requires both capability flags equal to 1.
4. `EXP011_FORBIDDEN_TOO_LONG_NON_SERVER`: policy rules 4 and 5 safety half.
   Any accepted non-SERVER value must have length at most 64.
5. `EXP011_ALLOWED_LOCAL`: policy rule 4 positive half. Every nonempty,
   atom-safe LOCAL value of length at most 64 with both flags set is accepted.
6. `EXP011_ALLOWED_OTHER`: policy rule 5 positive half. Every nonempty,
   atom-safe OTHER value of length at most 64 is accepted regardless of
   capability flags.
7. `EXP011_ALLOWED_SERVER`: policy rule 3 positive half. Every nonempty,
   atom-safe SERVER value up to the full legal maximum length 65 is accepted
   regardless of capability flags.

The four safety obligations encode rejection requirements and the three
allowed obligations encode the non-vacuous positive-access requirements. No
extra `EXP011_` assertions are present and no obligation condition is weakened.
