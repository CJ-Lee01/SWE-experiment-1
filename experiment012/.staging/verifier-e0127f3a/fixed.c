#include <stddef.h>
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
static unsigned int
ebt_snat_tg(struct sk_buff *skb, const struct xt_action_param *par)
{
	const struct ebt_nat_info *info = par->targinfo;

	if (skb_ensure_writable(skb, 0))
		return EBT_DROP;

	ether_addr_copy(eth_hdr(skb)->h_source, info->mac);
	if (!(info->target & NAT_ARP_BIT) &&
	    eth_hdr(skb)->h_proto == htons(ETH_P_ARP)) {
		const struct arphdr *ap;
		struct arphdr _ah;

		if (skb_ensure_writable(skb, sizeof(_ah) + ETH_ALEN))
			return EBT_DROP;

		ap = skb_header_pointer(skb, 0, sizeof(_ah), &_ah);
		if (ap == NULL)
			return EBT_DROP;
		if (ap->ar_hln != ETH_ALEN)
			goto out;
		if (skb_store_bits(skb, sizeof(_ah), info->mac, ETH_ALEN))
			return EBT_DROP;
	}
out:
	return info->target | ~EBT_VERDICT_BITS;
}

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
