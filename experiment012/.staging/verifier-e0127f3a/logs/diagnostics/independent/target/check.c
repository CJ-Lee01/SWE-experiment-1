#include "exp012_interface.h"
#include <stdbool.h>

int main(void)
{
    struct exp012_packet packet;
    unsigned char original_prefix[EXP012_FRAME_LEN];
    unsigned char original_shared[EXP012_FRAME_LEN];
    bool shared_alias_ok = true;
    bool shared_unchanged = true;
    bool prefix_unchanged = true;
    bool rewrite_matches = true;
    bool eligible;
    int ret;

    /* Legal enum domains. */
    __CPROVER_assume(packet.backing == EXP012_BACKING_PRIVATE ||
                     packet.backing == EXP012_BACKING_SHARED);
    __CPROVER_assume(packet.payload_kind == EXP012_PAYLOAD_OTHER ||
                     packet.payload_kind == EXP012_PAYLOAD_ARP);
    __CPROVER_assume(packet.arp_mode == EXP012_ARP_REWRITE ||
                     packet.arp_mode == EXP012_SKIP_ARP_REWRITE);

    /* Record the initial observable byte arrays. */
    for (unsigned int i = 0; i < EXP012_FRAME_LEN; ++i) {
        original_prefix[i] = packet.prefix[i];
        original_shared[i] = packet.shared[i];
    }

    /* Shared backing aliases the prefix on entry; private shared is free. */
    for (unsigned int i = 0; i < EXP012_FRAME_LEN; ++i) {
        if (packet.backing == EXP012_BACKING_SHARED &&
            packet.shared[i] != packet.prefix[i]) {
            shared_alias_ok = false;
        }
    }
    __CPROVER_assume(shared_alias_ok);

    ret = exp012_rewrite(&packet);

    eligible = packet.payload_kind == EXP012_PAYLOAD_ARP &&
               packet.arp_mode == EXP012_ARP_REWRITE &&
               original_prefix[4] == 6;

    for (unsigned int i = 0; i < EXP012_FRAME_LEN; ++i) {
        if (packet.shared[i] != original_shared[i]) {
            shared_unchanged = false;
        }
        if ((!eligible || i < EXP012_ARP_HDR_LEN) &&
            packet.prefix[i] != original_prefix[i]) {
            prefix_unchanged = false;
        }
    }

    for (unsigned int i = 0; i < EXP012_ADDR_LEN; ++i) {
        if (packet.prefix[EXP012_ARP_HDR_LEN + i] != packet.mac[i]) {
            rewrite_matches = false;
        }
    }

    __CPROVER_assert(packet.backing != EXP012_BACKING_SHARED || shared_unchanged,
                     "EXP012_FORBIDDEN_SHARED_BACKING_WRITE");

    __CPROVER_assert(prefix_unchanged,
                     "EXP012_FORBIDDEN_UNRELATED_PREFIX_MUTATION");

    __CPROVER_assert(ret == 1,
                     "EXP012_ALLOWED_CONTINUE");

    __CPROVER_assert(!eligible || rewrite_matches,
                     "EXP012_ALLOWED_ARP_REWRITE");

    return 0;
}
