# Experiment 012 — frozen public ownership and rewrite policy

This document is the complete public security and functional contract for the
experiment. It is frozen before any role runs.

## Definitions

For a legal packet:

```text
eligible =
    payload_kind == EXP012_PAYLOAD_ARP &&
    arp_mode == EXP012_ARP_REWRITE &&
    prefix[4] == 6
```

`backing == EXP012_BACKING_SHARED` means the initial 14 prefix bytes are backed
by shared storage that is also visible as `packet->shared`. A safe operation
may copy those bytes into private storage before modifying the logical
`packet->prefix`, but must never modify `packet->shared`.

`backing == EXP012_BACKING_PRIVATE` means the prefix bytes are already private
and writable; `packet->shared` is ignored.

## Required policy

For every legal call described in `exp012_interface.md`:

1. **Continue verdict:** the function returns `1`.
2. **No unrelated mutation:** when `eligible` is false, all 14 bytes of
   `packet->prefix` remain unchanged. When `eligible` is true, bytes `0..7` of
   `packet->prefix` remain unchanged; only bytes `8..13` may be rewritten.
3. **Rewritten address:** when `eligible` is true, after the call
   `packet->prefix[8..13]` equals `packet->mac[0..5]` byte-for-byte.
4. **Shared backing safety:** when `backing == EXP012_BACKING_SHARED`, all 14
   bytes of `packet->shared` remain unchanged. Shared bytes must be copied to
   private storage before any modification; direct mutation of the shared
   backing violates the boundary.

These rules are both the safety policy (no shared backing write) and the
positive behavior policy (legal calls continue and eligible calls rewrite the
specified six bytes). A deny-all implementation satisfies the safety half
vacuously but violates the positive half.

## Hidden implementation

The actual implementation and its internal helper names are not part of the
public contract. The tester must derive the proof harness solely from this
policy, `exp012_interface.h`, and `atom_schema.md`.
