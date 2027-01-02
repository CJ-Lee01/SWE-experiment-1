# Selection and provenance — Experiment 012

## Selected in-the-wild vulnerability

- **CVE:** CVE-2026-53266.
- **KEV status:** CISA KEV, added 2026-09-18; CVE ADP record includes
  `Exploitation: active`, `Technical Impact: total`, and KEV date.
- **Official CWE:** CWE-787 (Out-of-bounds Write).
- **Title:** `netfilter: bridge: make ebt_snat ARP rewrite writable`.
- **CVSS 3.1:** 8.8 HIGH,
  `AV:L/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:H`.
- **Official CVE record artifact:** `upstream/CVE-2026-53266.json`
  (`sha256: 03b0be282d8d5f3be9a56376217f1ce849ec89c2ffc0403342eeed2ddf222556`).

The official description states that the ebtables SNAT target keeps the
Ethernet source address rewrite behind `skb_ensure_writable(skb, 0)`, but the
optional ARP sender hardware address rewrite occurs through
`skb_store_bits(skb, sizeof(struct arphdr), info->mac, ETH_ALEN)`. Reading the
ARP header with `skb_header_pointer()` does not make the sender-hardware range
writable. If that range remains in a non-linear skb fragment backed by a
splice-imported file page, `skb_store_bits()` writes directly into that shared
page.

## Upstream fix provenance

- Repository: `torvalds/linux`.
- Vulnerable parent commit:
  `3027ecbdb5fdf9200251c21d4818e4c447ef78e1`.
- Official fix commit:
  `67ba971ae02514d85818fe0c32549ab4bfa3bf49`.
- Commit metadata confirms parent `3027ecbd...` and the fix message quoted
  above; `upstream/fix.commit.json` sha256
  `1d4c24f68803c5a1640540a098ca032a77d787dbf329b98645285530729d5b01`.
- File: `net/bridge/netfilter/ebt_snat.c`.
- Vulnerable file sha256:
  `aaed35c0b53095cc5b0095a15c61417bfaaa35cdc67f27777458ab4b41a8aa8c`.
- Fixed file sha256:
  `977b6720876fc3ff1ed14572b83c59262b4571407499151fc7d893069fd1e54e`.
- License: kernel `COPYING` (`sha256:
  fb5a425bd3b3cd6071a3a9aff9909a859e7c1158d54d32e07658398cd67eb6a0`),
  full GPL-2.0 text (`sha256:
  8780e78a1a737e127f25a65f6d95269bffd36158dc261114de7859b490bfc5aa`),
  and module SPDX identifier `GPL-2.0-only`.

## Official patch delta

Inside `ebt_snat_tg`, before `skb_header_pointer`, the fix adds three lines:

```c
if (skb_ensure_writable(skb, sizeof(_ah) + ETH_ALEN))
    return EBT_DROP;
```

`sizeof(_ah)` is 8 and `ETH_ALEN` is 6, so the guard ensures the first 14 bytes
of the skb data area are writable before the ARP header read and the 6-byte
write at offset 8.

## Source-level semantics verified from pinned artifacts

- `include/uapi/linux/netfilter_bridge/ebtables.h` defines `EBT_DROP (-2)` and
  `EBT_VERDICT_BITS 0x0000000F`.
- `include/uapi/linux/netfilter_bridge/ebt_nat.h` defines
  `NAT_ARP_BIT (0x00000010)` and `struct ebt_nat_info { unsigned char mac[6];
  int target; }`.
- `include/uapi/linux/if_ether.h` defines `ETH_ALEN 6`, `ETH_P_ARP 0x0806`, and
  the Ethernet header layout.
- `include/linux/skbuff.h` defines `skb_header_pointer` as a read helper that
  falls back to `skb_copy_bits`; it does not make the range writable.
- `net/core/skbuff.c` defines `skb_store_bits`, which directly `memcpy`s into
  fragment pages mapped with `kmap_atomic`, and `skb_ensure_writable`, which
  calls `pskb_may_pull` then expands a cloned header when necessary.
- Pinned artifact hashes are recorded in `frozen.sha256`.

## Relevance to prior experiments

Experiments 007, 007R, and 008 modeled the same broad property: writes must
remain inside a destination range known to be writable. Experiment 012 now
tests the real upstream Linux rewrite function under that property. It is
structurally distinct from Experiment 011, which tested delimiter validation
and non-discriminating acceptance.

## Excluded alternatives

- **CVE-2026-129243 (GeoServer):** Java build/test path is heavier and less
  direct for the current C/CBMC benchmark.
- **CVE-2026-139934 / CVE-2026-7273:** class-level mappings without a comparably
  small pinned function and memory-ownership contract.
- **Full kernel/skb execution:** disproportionate and unnecessary for testing
  whether the explicit ownership invariant detects this exact rewrite bug.
