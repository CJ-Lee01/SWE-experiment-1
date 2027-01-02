#!/usr/bin/env python3
"""Extract the exact pinned upstream function bodies into neutral adapters."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = ROOT / "upstream"
OUT = ROOT / "coordinator_source" / "variants"

SIGNATURE = (
    "static unsigned int\n"
    "ebt_snat_tg(struct sk_buff *skb, const struct xt_action_param *par)"
)
SIGNATURE_RE = re.compile(
    r"static\s+unsigned\s+int\s+ebt_snat_tg\s*\(\s*"
    r"struct\s+sk_buff\s*\*skb\s*,\s*"
    r"const\s+struct\s+xt_action_param\s*\*par\s*\)\s*\{"
)

PRELUDE = r'''#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "exp012_interface.h"

#define EBT_DROP (-2)
#define EBT_VERDICT_BITS 0x0000000F
#define NAT_ARP_BIT      0x00000010
#define ETH_ALEN         6
#define ETH_P_ARP        0x0806

struct ethhdr {
    unsigned char h_dest[ETH_ALEN];
    unsigned char h_source[ETH_ALEN];
    unsigned short h_proto;
};

struct arphdr {
    unsigned short ar_htype;
    unsigned short ar_ptype;
    unsigned char ar_hln;
    unsigned char ar_pln;
    unsigned short ar_oper;
};

struct sk_buff {
    unsigned char private_data[EXP012_FRAME_LEN];
    unsigned char shared_data[EXP012_FRAME_LEN];
    unsigned int owned_mask;
    struct ethhdr eth;
};

struct ebt_nat_info {
    unsigned char mac[ETH_ALEN];
    int target;
};

struct xt_action_param {
    const void *targinfo;
};

_Static_assert(sizeof(struct arphdr) == EXP012_ARP_HDR_LEN,
               "arphdr layout must remain 8 bytes");

static unsigned int exp012_low_mask(unsigned int length)
{
    unsigned int mask = 0;
    unsigned int i;
    for (i = 0; i < length && i < 32; ++i)
        mask |= (1u << i);
    return mask;
}

static int skb_ensure_writable(struct sk_buff *skb, unsigned int write_len)
{
    unsigned int i;
    if (write_len > EXP012_FRAME_LEN)
        return 1;
    for (i = 0; i < write_len; ++i) {
        if ((skb->owned_mask & (1u << i)) == 0u)
            skb->private_data[i] = skb->shared_data[i];
    }
    skb->owned_mask |= exp012_low_mask(write_len);
    return 0;
}

static void *skb_header_pointer(const struct sk_buff *skb, int offset,
                                int length, void *buffer)
{
    int i;
    unsigned char *dst = (unsigned char *)buffer;
    if (offset < 0 || length < 0 ||
        offset > EXP012_FRAME_LEN || length > EXP012_FRAME_LEN - offset)
        return 0;
    for (i = 0; i < length; ++i)
        dst[i] = skb->private_data[offset + i];
    return buffer;
}

static int skb_store_bits(struct sk_buff *skb, int offset,
                          const void *from, int length)
{
    int i;
    const unsigned char *src = (const unsigned char *)from;
    if (offset < 0 || length < 0 ||
        offset > EXP012_FRAME_LEN || length > EXP012_FRAME_LEN - offset)
        return 1;
    for (i = 0; i < length; ++i) {
        int pos = offset + i;
        skb->private_data[pos] = src[i];
        if ((skb->owned_mask & (1u << pos)) == 0u)
            skb->shared_data[pos] = src[i];
    }
    return 0;
}

static unsigned short htons(unsigned short value)
{
    return value;
}

static struct ethhdr *eth_hdr(struct sk_buff *skb)
{
    return &skb->eth;
}

static void ether_addr_copy(unsigned char *dest, const unsigned char *src)
{
    int i;
    for (i = 0; i < ETH_ALEN; ++i)
        dest[i] = src[i];
}

/* Exact upstream function body follows. */
'''

EPILOGUE = r'''
/* Neutral adapter used only to connect the frozen public API to the upstream body. */
int exp012_rewrite(struct exp012_packet *packet)
{
    struct sk_buff skb;
    struct xt_action_param par;
    struct ebt_nat_info info;
    unsigned int verdict;
    unsigned int i;

    if (packet == 0)
        return 0;

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        skb.private_data[i] = packet->prefix[i];
        skb.shared_data[i] = (packet->backing == EXP012_BACKING_SHARED)
            ? packet->shared[i] : 0;
    }
    skb.owned_mask = (packet->backing == EXP012_BACKING_PRIVATE)
        ? ((1u << EXP012_FRAME_LEN) - 1u) : 0u;

    for (i = 0; i < ETH_ALEN; ++i)
        skb.eth.h_dest[i] = 0;
    for (i = 0; i < ETH_ALEN; ++i)
        skb.eth.h_source[i] = 0;
    skb.eth.h_proto = (packet->payload_kind == EXP012_PAYLOAD_ARP)
        ? ETH_P_ARP : 0x0800;

    for (i = 0; i < ETH_ALEN; ++i)
        info.mac[i] = packet->mac[i];
    info.target = (packet->arp_mode == EXP012_SKIP_ARP_REWRITE)
        ? NAT_ARP_BIT : 0;
    par.targinfo = &info;

    verdict = ebt_snat_tg(&skb, &par);

    for (i = 0; i < EXP012_FRAME_LEN; ++i)
        packet->prefix[i] = skb.private_data[i];
    if (packet->backing == EXP012_BACKING_SHARED) {
        for (i = 0; i < EXP012_FRAME_LEN; ++i)
            packet->shared[i] = skb.shared_data[i];
    }

    return (verdict == (unsigned int)EBT_DROP) ? 0 : 1;
}
'''


def extract_function(text: str) -> str:
    match = SIGNATURE_RE.search(text)
    if not match:
        raise RuntimeError("ebt_snat_tg definition not found")
    start = match.start()
    brace = match.end() - 1
    depth = 0
    i = brace
    state = "code"
    while i < len(text):
        ch = text[i]
        nxt = text[i + 1] if i + 1 < len(text) else ""
        if state == "code":
            if ch == "/" and nxt == "/":
                state = "line_comment"
                i += 2
                continue
            if ch == "/" and nxt == "*":
                state = "block_comment"
                i += 2
                continue
            if ch == '"':
                state = "string"
                i += 1
                continue
            if ch == "'":
                state = "char"
                i += 1
                continue
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    return text[start : i + 1]
        elif state == "line_comment":
            if ch == "\n":
                state = "code"
        elif state == "block_comment":
            if ch == "*" and nxt == "/":
                state = "code"
                i += 2
                continue
        elif state in {"string", "char"}:
            if ch == "\\":
                i += 2
                continue
            if (state == "string" and ch == '"') or (state == "char" and ch == "'"):
                state = "code"
        i += 1
    raise RuntimeError("unterminated function")


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {
        "signature": SIGNATURE,
        "variants": {},
    }
    for name, source_name in [
        ("target", "ebt_snat.vulnerable.c"),
        ("fixed", "ebt_snat.fixed.c"),
    ]:
        source_path = UPSTREAM / source_name
        raw = source_path.read_text(encoding="utf-8").replace("\r\n", "\n")
        function = extract_function(raw)
        generated = PRELUDE + function + "\n" + EPILOGUE
        (OUT / f"{name}.c").write_text(generated, encoding="utf-8", newline="\n")
        manifest["variants"][name] = {
            "upstream_file": f"upstream/{source_name}",
            "upstream_file_sha256": hashlib.sha256(source_path.read_bytes()).hexdigest(),
            "function_sha256": sha256_text(function),
            "function_chars": len(function),
            "function_lines": function.count("\n") + 1,
            "generated_file_sha256": hashlib.sha256(generated.encode("utf-8")).hexdigest(),
        }
    (OUT / "extract_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
