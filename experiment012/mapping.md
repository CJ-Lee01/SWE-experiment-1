# CVE mapping and model boundary — Experiment 012

## Exact source-to-model mapping

| Upstream construct | Neutral model | Included behavior |
|---|---|---|
| `struct sk_buff` data/head/frags | 14-byte logical `private_data`, 14-byte `shared_data`, `owned_mask` | Prefix contents, shared backing, and which bytes are known writable |
| `skb_ensure_writable(skb, n)` | Copy `n` shared bytes to private storage and set low `n` ownership bits | Success for `n <= 14`; `n = 0` makes no bytes writable |
| `skb_header_pointer(skb, 0, sizeof(_ah), &_ah)` | Bounded read from the logical prefix into `_ah` | Safe read only; no write side effect |
| `ap->ar_hln` | Byte `prefix[4]` fields of the 8-byte `struct arphdr` copy | ARP rewrite proceeds only when hardware-address length is 6 |
| `skb_store_bits(skb, 8, info->mac, 6)` | Write bytes 8..13; unowned bits also update `shared_data` | Direct fragment write when range was not made writable |
| Ethernet `h_source` rewrite | Separate Ethernet header field outside the 14-byte data model | Treated as the pre-existing intentional path; not scored |

The model deliberately preserves the exact vulnerable and fixed function bodies.
It abstracts skb fragment lists and page tables into an ownership bitmask and a
shared backing array.

## Why this is CVE-2026-53266 and not merely a CWE analogy

1. The code under proof is the exact `ebt_snat_tg` function from the pinned
   upstream parent and fix commits.
2. The patch delta is exactly the three-line range-writability guard from the
   official fix commit.
3. The policy's shared backing corresponds to the splice-imported non-linear
   fragment described in the CVE record and fix commit.
4. The score depends on the exact offset 8, length 6, and 14-byte ensured range
   in the real function.

## What remains outside the model

- Kernel build, Kconfig, bridge hooks, ebtables rule installation, and
  namespace privileges.
- Actual skb fragment lists, page-cache aliasing, `kmap_atomic`, splice setup,
  and allocator failure.
- Whether an attacker can reliably prepare the shared backing in a live kernel
  or convert the write into privilege escalation.
- Full network packet parsing or non-ARP ebtables behavior.

## Relation to Experiments 007, 007R, and 008

Those experiments tested synthetic or CTF-derived destination-capacity guards.
Experiment 012 tests a real KEV-listed kernel code path with the same underlying
invariant class: a write is legal only inside a destination range known to be
writable. It upgrades that mapping from class similarity to a source-faithful
retrospective detection result within the stated bounded ownership model.
