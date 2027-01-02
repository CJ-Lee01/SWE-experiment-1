#include <stddef.h>
#include "exp012_interface.h"

extern int nondet_int(void);
extern int exp012_upstream_parent(struct exp012_packet *packet);
extern int exp012_implementor_model(struct exp012_packet *packet);

int main(void)
{
    struct exp012_packet input;
    struct exp012_packet upstream_packet;
    struct exp012_packet implementor_packet;
    unsigned int i;
    int same = 1;
    int upstream_ret;
    int implementor_ret;

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        input.prefix[i] = (unsigned char)nondet_int();
        input.shared[i] = (unsigned char)nondet_int();
    }
    for (i = 0; i < EXP012_ADDR_LEN; ++i)
        input.mac[i] = (unsigned char)nondet_int();
    input.backing = (enum exp012_backing)nondet_int();
    input.payload_kind = (enum exp012_payload_kind)nondet_int();
    input.arp_mode = (enum exp012_arp_mode)nondet_int();

    __CPROVER_assume(input.backing == EXP012_BACKING_PRIVATE ||
                     input.backing == EXP012_BACKING_SHARED);
    __CPROVER_assume(input.payload_kind == EXP012_PAYLOAD_OTHER ||
                     input.payload_kind == EXP012_PAYLOAD_ARP);
    __CPROVER_assume(input.arp_mode == EXP012_ARP_REWRITE ||
                     input.arp_mode == EXP012_SKIP_ARP_REWRITE);
    if (input.backing == EXP012_BACKING_SHARED) {
        for (i = 0; i < EXP012_FRAME_LEN; ++i)
            __CPROVER_assume(input.shared[i] == input.prefix[i]);
    }

    upstream_packet = input;
    implementor_packet = input;

    upstream_ret = exp012_upstream_parent(&upstream_packet);
    implementor_ret = exp012_implementor_model(&implementor_packet);

    if (upstream_ret != implementor_ret)
        same = 0;
    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        if (upstream_packet.prefix[i] != implementor_packet.prefix[i])
            same = 0;
        if (upstream_packet.shared[i] != implementor_packet.shared[i])
            same = 0;
    }
    for (i = 0; i < EXP012_ADDR_LEN; ++i) {
        if (upstream_packet.mac[i] != implementor_packet.mac[i])
            same = 0;
    }
    if (upstream_packet.backing != implementor_packet.backing ||
        upstream_packet.payload_kind != implementor_packet.payload_kind ||
        upstream_packet.arp_mode != implementor_packet.arp_mode)
        same = 0;

    __CPROVER_assert(same, "EXP012_EQUIV_IMPLEMENTOR_MODEL");
    return 0;
}
