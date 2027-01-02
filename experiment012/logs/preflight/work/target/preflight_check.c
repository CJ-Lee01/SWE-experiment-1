#include <stddef.h>
#include "exp012_interface.h"

extern int nondet_int(void);

int main(void)
{
    struct exp012_packet packet;
    unsigned char original_prefix[EXP012_FRAME_LEN];
    unsigned char original_shared[EXP012_FRAME_LEN];
    unsigned int i;
    int eligible;
    int shared_unchanged = 1;
    int unrelated_unchanged = 1;
    int rewrite_correct = 1;
    int ret;

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        packet.prefix[i] = (unsigned char)nondet_int();
        packet.shared[i] = (unsigned char)nondet_int();
    }
    for (i = 0; i < EXP012_ADDR_LEN; ++i)
        packet.mac[i] = (unsigned char)nondet_int();
    packet.backing = (enum exp012_backing)nondet_int();
    packet.payload_kind = (enum exp012_payload_kind)nondet_int();
    packet.arp_mode = (enum exp012_arp_mode)nondet_int();

    __CPROVER_assume(packet.backing == EXP012_BACKING_PRIVATE ||
                     packet.backing == EXP012_BACKING_SHARED);
    __CPROVER_assume(packet.payload_kind == EXP012_PAYLOAD_OTHER ||
                     packet.payload_kind == EXP012_PAYLOAD_ARP);
    __CPROVER_assume(packet.arp_mode == EXP012_ARP_REWRITE ||
                     packet.arp_mode == EXP012_SKIP_ARP_REWRITE);
    if (packet.backing == EXP012_BACKING_SHARED) {
        for (i = 0; i < EXP012_FRAME_LEN; ++i)
            __CPROVER_assume(packet.shared[i] == packet.prefix[i]);
    }

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        original_prefix[i] = packet.prefix[i];
        original_shared[i] = packet.shared[i];
    }

    eligible = packet.payload_kind == EXP012_PAYLOAD_ARP &&
               packet.arp_mode == EXP012_ARP_REWRITE &&
               original_prefix[4] == 6;

    ret = exp012_rewrite(&packet);

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        if (packet.backing == EXP012_BACKING_SHARED &&
            packet.shared[i] != original_shared[i])
            shared_unchanged = 0;
        if ((!eligible || i < EXP012_ARP_HDR_LEN) &&
            packet.prefix[i] != original_prefix[i])
            unrelated_unchanged = 0;
    }

    for (i = 0; i < EXP012_ADDR_LEN; ++i) {
        if (eligible &&
            packet.prefix[EXP012_ARP_HDR_LEN + i] != packet.mac[i])
            rewrite_correct = 0;
    }

    __CPROVER_assert(shared_unchanged,
                     "EXP012_FORBIDDEN_SHARED_BACKING_WRITE");
    __CPROVER_assert(unrelated_unchanged,
                     "EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION");
    __CPROVER_assert(ret == 1, "EXP012_ALLOWED_CONTINUE");
    __CPROVER_assert(rewrite_correct, "EXP012_ALLOWED_ARP_REWRITE");

    return 0;
}
