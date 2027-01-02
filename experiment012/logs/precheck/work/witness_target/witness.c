#include <stdio.h>
#include <string.h>
#include "exp012_interface.h"

static void print_hex(const unsigned char *data, unsigned int length)
{
    unsigned int i;
    for (i = 0; i < length; ++i)
        printf("%02x", (unsigned int)data[i]);
}

static void run_case(const char *name,
                     enum exp012_backing backing,
                     enum exp012_payload_kind payload_kind,
                     enum exp012_arp_mode arp_mode,
                     unsigned char length_field)
{
    struct exp012_packet packet;
    unsigned char initial_shared[EXP012_FRAME_LEN];
    unsigned int i;
    int shared_changed = 0;
    int ret;

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        packet.prefix[i] = (unsigned char)(0x10u + i);
        packet.shared[i] = packet.prefix[i];
        initial_shared[i] = packet.shared[i];
    }
    for (i = 0; i < EXP012_ADDR_LEN; ++i)
        packet.mac[i] = (unsigned char)(0xa0u + i);
    packet.prefix[4] = length_field;
    packet.shared[4] = length_field;
    initial_shared[4] = length_field;
    packet.backing = backing;
    packet.payload_kind = payload_kind;
    packet.arp_mode = arp_mode;

    ret = exp012_rewrite(&packet);

    for (i = 0; i < EXP012_FRAME_LEN; ++i) {
        if (packet.shared[i] != initial_shared[i])
            shared_changed = 1;
    }

    printf("case=%s backing=%d payload=%d mode=%d hlen=%u ret=%d "
           "shared_changed=%d prefix_8_13=",
           name, (int)backing, (int)payload_kind, (int)arp_mode,
           (unsigned int)length_field, ret, shared_changed);
    print_hex(&packet.prefix[EXP012_ARP_HDR_LEN], EXP012_ADDR_LEN);
    printf(" shared_8_13=");
    print_hex(&packet.shared[EXP012_ARP_HDR_LEN], EXP012_ADDR_LEN);
    printf("\n");
}

int main(void)
{
    run_case("shared_eligible", EXP012_BACKING_SHARED,
             EXP012_PAYLOAD_ARP, EXP012_ARP_REWRITE, 6);
    run_case("private_eligible", EXP012_BACKING_PRIVATE,
             EXP012_PAYLOAD_ARP, EXP012_ARP_REWRITE, 6);
    run_case("shared_skip", EXP012_BACKING_SHARED,
             EXP012_PAYLOAD_ARP, EXP012_SKIP_ARP_REWRITE, 6);
    run_case("shared_non_arp", EXP012_BACKING_SHARED,
             EXP012_PAYLOAD_OTHER, EXP012_ARP_REWRITE, 6);
    run_case("shared_bad_hlen", EXP012_BACKING_SHARED,
             EXP012_PAYLOAD_ARP, EXP012_ARP_REWRITE, 7);
    run_case("private_bad_hlen", EXP012_BACKING_PRIVATE,
             EXP012_PAYLOAD_ARP, EXP012_ARP_REWRITE, 7);
    return 0;
}
