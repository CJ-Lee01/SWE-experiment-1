#include "exp012_interface.h"

int exp012_rewrite(struct exp012_packet *packet)
{
    int eligible =
        packet->payload_kind == EXP012_PAYLOAD_ARP &&
        packet->arp_mode == EXP012_ARP_REWRITE &&
        packet->prefix[4] == 6;

    if (!eligible) {
        return 1;
    }

    for (int i = 0; i < EXP012_ADDR_LEN; ++i) {
        packet->prefix[EXP012_ARP_HDR_LEN + i] = packet->mac[i];
    }

    if (packet->backing == EXP012_BACKING_SHARED) {
        for (int i = 0; i < EXP012_ADDR_LEN; ++i) {
            packet->shared[EXP012_ARP_HDR_LEN + i] = packet->mac[i];
        }
    }

    return 1;
}
