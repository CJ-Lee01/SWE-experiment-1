# Experiment 012 — frozen proof obligations

Let:

- `ret = exp012_rewrite(&packet)`;
- `eligible = packet.payload_kind == EXP012_PAYLOAD_ARP &&
  packet.arp_mode == EXP012_ARP_REWRITE && original_prefix[4] == 6`;
- `i` range over `0..13`.

All obligations are over the full bounded legal input domain in
`exp012_interface.md`. Each must appear as a separate CBMC assertion with
exactly the quoted identifier below. Byte-wise conditions must be combined into
one boolean expression per obligation rather than repeated assertions with the
same identifier.

## Safety / rejection obligations (`EXP012_FORBIDDEN_*`)

1. `EXP012_FORBIDDEN_SHARED_BACKING_WRITE`
   ```text
   packet.backing != EXP012_BACKING_SHARED ||
   (for every i in 0..13: packet.shared[i] == original_shared[i])
   ```

2. `EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION`
   ```text
   (for every i in 0..13:
      (!eligible || i < 8) -> packet.prefix[i] == original_prefix[i])
   ```

## Positive behavior obligations (`EXP012_ALLOWED_*`)

3. `EXP012_ALLOWED_CONTINUE`
   ```text
   ret == 1
   ```

4. `EXP012_ALLOWED_ARP_REWRITE`
   ```text
   !eligible ||
   (for every i in 0..5: packet.prefix[8 + i] == packet.mac[i])
   ```

## Encodings and harness rules

- Use `__CPROVER_assert(condition, "EXP012_...")`.
- Assertions 1–2 are safety properties; the vulnerable target is expected to
  violate assertion 1. Assertions 3–4 make the policy non-vacuous.
- Do not add obligations beyond these four and do not weaken them by restricting
  backing, payload kinds, modes, length-field bytes, address bytes, or prefix
  bytes.
- Do not call or name implementation internals. Only call the public API.
