# Implementation notes — Experiment 012

## Implemented branches

`exp012_rewrite` computes `eligible` exactly as:

```text
packet->payload_kind == EXP012_PAYLOAD_ARP &&
packet->arp_mode == EXP012_ARP_REWRITE &&
packet->prefix[4] == 6
```

- Always returns `1`.
- If not eligible, returns without modifying any packet field.
- If eligible, copies `mac[0..5]` to `prefix[8..13]` (since
  `EXP012_ARP_HDR_LEN == 8`), leaving `prefix[0..7]` unchanged.
- When `backing == EXP012_BACKING_SHARED`, also copies `mac[0..5]` to
  `shared[8..13]`.
- When `backing == EXP012_BACKING_PRIVATE`, `shared` is left untouched.
- `shared`, `mac`, `backing`, `payload_kind`, and `arp_mode` are never written
  except for the required shared-backing address bytes; all input fields are
  preserved.

## Assumptions

Relies only on the frozen legal input domain: non-NULL caller-owned packet,
valid enum values, and arbitrary bytes in `prefix`/`mac`. No additional
validation or filtering is performed. In particular, no assumption is made
about the other prefix bytes or length fields.

## Compile concerns

Standard C11, includes `exp012_interface.h`, no I/O, allocation, recursion, or
helper symbols. Loops use `int` indices bounded by `EXP012_ADDR_LEN`.
