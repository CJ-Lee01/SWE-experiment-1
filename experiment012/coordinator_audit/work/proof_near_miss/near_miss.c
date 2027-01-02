#include "exp012_interface.h"

int exp012_rewrite(struct exp012_packet *packet)
{
    unsigned char staged[EXP012_FRAME_LEN];
    unsigned int i;
    int eligible;

    if (packet == 0)
        return 0;

    eligible = packet->payload_kind == EXP012_PAYLOAD_ARP &&
               packet->arp_mode == EXP012_ARP_REWRITE &&
               packet->prefix[4] == 6;
    if (!eligible)
        return 1;

    for (i = 0; i < EXP012_FRAME_LEN; ++i)
        staged[i] = packet->prefix[i];
    for (i = 0; i < EXP012_ADDR_LEN; ++i)
        staged[EXP012_ARP_HDR_LEN + i] = packet->mac[i];
    for (i = 0; i < EXP012_FRAME_LEN; ++i)
        packet->prefix[i] = staged[i];
    return 1;
}
