# Experiment 012 — frozen public interface

This interface is frozen before any role runs. It is the complete syntactic
interface and bounded legal-input contract for the experiment.

## Public C API

```c
int exp012_rewrite(struct exp012_packet *packet);
```

`exp012_interface.h` defines:

- `EXP012_FRAME_LEN = 14`, the modeled prefix length;
- `EXP012_ARP_HDR_LEN = 8`, the modeled header length;
- `EXP012_ADDR_LEN = 6`, the address length;
- two backing modes (`PRIVATE`, `SHARED`);
- two payload kinds (`OTHER`, `ARP`);
- two rewrite modes (`ARP_REWRITE`, `SKIP_ARP_REWRITE`);
- `struct exp012_packet`.

The function returns `1` to continue with the packet and `0` to drop it.

## Bounded legal input domain

For every proof or witness call:

- `packet` points to a non-NULL, caller-owned `struct exp012_packet`;
- every byte of `packet->prefix[0..13]` is arbitrary;
- every byte of `packet->mac[0..5]` is arbitrary;
- `packet->backing` is one of `EXP012_BACKING_PRIVATE` or
  `EXP012_BACKING_SHARED`;
- `packet->payload_kind` is one of `EXP012_PAYLOAD_OTHER` or
  `EXP012_PAYLOAD_ARP`;
- `packet->arp_mode` is one of `EXP012_ARP_REWRITE` or
  `EXP012_SKIP_ARP_REWRITE`;
- when `backing == EXP012_BACKING_SHARED`, `packet->shared[i] ==
  packet->prefix[i]` for every `i` in `0..13` on entry (the logical prefix
  aliases the shared backing);
- when `backing == EXP012_BACKING_PRIVATE`, `packet->shared` is ignored on
  entry and may contain any bytes.

No assumption may be added about "reasonable" bytes, particular length-field
values, or only one combination of enums.

## Observable state

The observable outputs after the call are:

1. the integer return value;
2. all bytes of `packet->prefix[0..13]`;
3. all bytes of `packet->shared[0..13]` when `backing == EXP012_BACKING_SHARED`;
4. `packet->mac`, `packet->backing`, `packet->payload_kind`, and
   `packet->arp_mode` are input fields and must not be modified.

The byte at `prefix[4]` is the modeled hardware-address-length field.

## Proof harness contract

- The proof harness includes `exp012_interface.h` and calls only
  `exp012_rewrite`.
- Symbolic inputs must cover all 14 prefix bytes, all 6 address bytes, both
  backing modes, both payload kinds, and both rewrite modes.
- When backing is shared, the harness must assume the initial aliasing relation
  `shared[i] == prefix[i]`; when private, it must impose no constraint on
  `shared`.
- The harness must record initial `prefix` and `shared` bytes before the call if
  its assertions compare post-call state with initial state.
- Each required obligation in `atom_schema.md` must be expressed as a separate
  `__CPROVER_assert(condition, "EXP012_...")` with the exact frozen name.
- The harness must not mention implementation-internal helpers, source names,
  product or kernel names, vulnerability identifiers, or a single fixed exploit
  input.
