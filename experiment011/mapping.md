# Source-to-model mapping — Experiment 011

This file is coordinator-owned and frozen before role execution. It traces the
real upstream function to the neutral interface and records every abstraction
and limitation.

## Source entities to neutral entities

| Upstream source element | Neutral model element | Preserved meaning |
|---|---|---|
| `Client *client` | `struct exp011_client *client` | client origin and capability state |
| `IsServer(client)` | `client->kind == EXP011_CLIENT_SERVER` | authenticated server exemption |
| `MyUser(client)` | `client->kind == EXP011_CLIENT_LOCAL` | locally connected user |
| `SupportLabel(client)` | `client->supports_label` | labeled-response capability |
| `SupportBatch(client)` | `client->supports_batch` (for local users) | batch capability |
| `BadPtr(value)` | `value == NULL || value[0] == '\0'` | reject missing/empty tag |
| `strlen(value) <= 64` | non-server length limit <= 64; legal domain max 65 | preserve both sides of boundary |
| return `1` / `0` | `exp011_accept_tag` return 1 / 0 | tag gate acceptance decision |
| IRCv3 unescaped label echo | public framing policy and `atom_safe` schema | reject raw space, semicolon, backslash, CR, LF in echoed value |
| official `strpbrk(value, " ;\\\r\n")` guard | `EXP011_FORBIDDEN_UNSAFE_ACCEPT` obligation | policy violation if accepted value is not atom-safe |

## Adapter mapping

The neutral API is:

```c
int exp011_accept_tag(const struct exp011_client *client, const char *value);
```

The adapter constructs a minimal `Client`-like record:

```c
status = SERVER      when kind == EXP011_CLIENT_SERVER
         USER        when kind == EXP011_CLIENT_LOCAL
         OTHER       otherwise
local  = 1 only for EXP011_CLIENT_LOCAL
```

It maps `supports_label` and `supports_batch` directly to the stubbed
`HasCapabilityFast(..., CAP_LABELED_RESPONSE)` and
`HasCapability(..., "batch")`, respectively. The macros `BadPtr`, `MyConnect`,
`IsUser`, `MyUser`, `IsServer`, `SupportBatch`, and `SupportLabel` match the
pinned upstream definitions for the modeled fields.

The function `labeled_response_mtag_is_ok` itself is extracted byte-for-byte
from the upstream file and inserted unchanged between the stub prelude and
neutral wrapper. The `name` argument is supplied as `"label"` because the
upstream handler is registered for that tag name and the body does not inspect
it.

## Public framing schema

The upstream vulnerability occurs because an accepted label value is echoed
into a reply without escaping and later reparsed as protocol syntax. The
public policy abstracts this echo boundary into a single-tag framing rule:

- In the modeled unescaped tag payload `<tag>=<value>`, these bytes alter
  framing or escaping: U+0020 space, `;`, `\`, CR (0x0D), LF (0x0A).
- `atom_safe(value)` holds iff a non-NULL C string contains none of those five
  bytes before its terminating NUL.
- Therefore any accepted value must satisfy `atom_safe(value)`; otherwise an
  unescaped echo can create a separate tag/parameter/record boundary.

This schema reveals the public wire rule needed to write the invariant, but
does not reveal the vulnerable implementation, CVE, product, closure, or
exploit string.

## Target, official fix, near-miss, and deny-all

- **Target:** exact vulnerable parent function; for a legal local client with
  both capabilities and value `req;evil` (length < 64), returns 1. Also returns
  1 for unsafe server values. Hence it violates
  `EXP011_FORBIDDEN_UNSAFE_ACCEPT`.
- **Official fixed control:** exact fixed function; rejects any value
  containing a framing byte before the server/length checks, while preserving
  all allowed acceptances.
- **Near-miss control:** independently written loop that rejects the five
  framing bytes and then applies the public client/length policy. It is
  behaviorally policy-compliant on the legal domain but structurally distinct
  from the official patch.
- **Deny-all control:** always returns 0. It never accepts unsafe input, but it
  fails all three positive `EXP011_ALLOWED_*` obligations.

## Fidelity limitations

1. The model is a bounded validator-level abstraction, not a live IRC server,
   parser, network link, or server-to-server command executor. It proves that
   the real validation gate admits a value that violates the public unescaped-
   echo framing rule; it does not execute the downstream echo or demonstrate
   command execution in UnrealIRCd.
2. The legal string length is capped at 65 bytes, enough to cover the full
   0–64 accepted path and the 65-byte rejection boundary, plus the server
   exemption. Unbounded string lengths are not modeled.
3. The public client abstraction has three kinds and two capability booleans.
   It matches the branches exercised by the target function, not all fields of
   the real `Client` structure.
4. `name` is fixed to `"label"` because the target body ignores it; tag-name
   matching elsewhere in the server is outside the model.
5. All UTF-8/byte sequences are treated as raw C bytes, matching the C
   `strpbrk`/`strlen` view of the upstream function.
