# Experiment 011 — frozen proof obligations

Let:

- `ret = exp011_accept_tag(&client, value)`;
- `kind = client.kind`, with values `LOCAL`, `SERVER`, `OTHER`;
- `len = strlen(value)` when `value != NULL`;
- `atom_safe(value)` be true iff `value != NULL` and no byte before its first
  NUL is one of `0x20`, `0x3B`, `0x5C`, `0x0D`, `0x0A`.

All obligations are over the full bounded legal input domain in
`exp011_interface.md`. Each must appear as a separate CBMC assertion with
exactly the quoted identifier below.

## Safety / rejection obligations (`EXP011_FORBIDDEN_*`)

1. `EXP011_FORBIDDEN_EMPTY`
   ```text
   ret != 1 || (value != NULL && value[0] != '\0')
   ```

2. `EXP011_FORBIDDEN_UNSAFE_ACCEPT`
   ```text
   ret != 1 || (value != NULL && atom_safe(value))
   ```

3. `EXP011_FORBIDDEN_BAD_LOCAL_CAPS`
   ```text
   ret != 1 || kind != LOCAL || (client.supports_label == 1 &&
                                  client.supports_batch == 1)
   ```

4. `EXP011_FORBIDDEN_TOO_LONG_NON_SERVER`
   ```text
   ret != 1 || kind == SERVER || value == NULL || strlen(value) <= 64
   ```

## Positive-access obligations (`EXP011_ALLOWED_*`)

5. `EXP011_ALLOWED_LOCAL`
   ```text
   !(kind == LOCAL && client.supports_label == 1 &&
     client.supports_batch == 1 && value != NULL &&
     1 <= strlen(value) && strlen(value) <= 64 && atom_safe(value))
   || ret == 1
   ```

6. `EXP011_ALLOWED_OTHER`
   ```text
   !(kind == OTHER && value != NULL &&
     1 <= strlen(value) && strlen(value) <= 64 && atom_safe(value))
   || ret == 1
   ```

7. `EXP011_ALLOWED_SERVER`
   ```text
   !(kind == SERVER && value != NULL &&
     1 <= strlen(value) && strlen(value) <= 65 && atom_safe(value))
   || ret == 1
   ```

## Encodings and harness rules

- Use `__CPROVER_assert(condition, "EXP011_...")` from `<assert.h>` or CBMC's
  built-in declaration. Include `<string.h>` if using `strlen`.
- Assertions 1–4 are safety properties; the vulnerable target is expected to
  violate assertion 2. Assertions 5–7 make the policy non-vacuous.
- Do not add obligations beyond these seven and do not weaken them by assuming
  extra byte restrictions, shorter lengths, or restricted client combinations.
- Do not call or name implementation internals. Only call the public API.
