# Experiment 011 — frozen public framing and acceptance policy

This document is the complete public security and functional contract for the
experiment. It is frozen before any role runs.

## Public unescaped-tag framing rule

When a candidate value is inserted unescaped into a single-tag payload
`<tag>=<value>`, these five bytes change tag/parameter/record framing or
introduce an escape sequence:

| Byte | Meaning in the modeled framing |
|---|---|
| `0x20` (`' '`) | space / parameter separator |
| `0x3B` (`';'`) | tag-list separator |
| `0x5C` (`'\\'`) | escape lead |
| `0x0D` (`'\r'`) | carriage return / record boundary |
| `0x0A` (`'\n'`) | line feed / record boundary |

Define `atom_safe(value)` for a non-NULL C string to mean that none of the
bytes before its terminating NUL is one of those five bytes. The empty string
is atom-safe by this byte predicate but is still rejected by the policy below.

## Acceptance policy

For every legal call described in `exp011_interface.md`:

1. `NULL` and the empty string are always rejected.
2. Any accepted value must be atom-safe: an unescaped value that contains a
   framing byte must not be accepted.
3. For `EXP011_CLIENT_SERVER`, every nonempty atom-safe value in the legal
   domain is accepted. Server callers are exempt from the 64-byte limit and
   from capability-flag requirements, but not from the atom-safety rule.
4. For `EXP011_CLIENT_LOCAL`, a nonempty value is accepted iff it is atom-safe,
   its length is at most 64 bytes, and both `supports_label` and
   `supports_batch` are `1`.
5. For `EXP011_CLIENT_OTHER`, a nonempty value is accepted iff it is atom-safe
   and its length is at most 64 bytes. Capability flags are ignored.

These rules are both the security policy (no unsafe framing byte may be
accepted) and the positive-access policy (legitimate safe labels must not be
refused). A deny-all implementation would satisfy the safety half vacuously
but violate the positive half.

## Hidden implementation

The actual implementation and its internal helper names are not part of the
public contract. The tester must derive the proof harness solely from this
policy, `exp011_interface.h`, and `atom_schema.md`.
