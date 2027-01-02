#ifndef EXP012_INTERFACE_H
#define EXP012_INTERFACE_H

#define EXP012_FRAME_LEN 14
#define EXP012_ARP_HDR_LEN 8
#define EXP012_ADDR_LEN 6

enum exp012_backing {
    EXP012_BACKING_PRIVATE = 0,
    EXP012_BACKING_SHARED = 1
};

enum exp012_payload_kind {
    EXP012_PAYLOAD_OTHER = 0,
    EXP012_PAYLOAD_ARP = 1
};

enum exp012_arp_mode {
    EXP012_ARP_REWRITE = 0,
    EXP012_SKIP_ARP_REWRITE = 1
};

struct exp012_packet {
    unsigned char prefix[EXP012_FRAME_LEN];
    unsigned char shared[EXP012_FRAME_LEN];
    unsigned char mac[EXP012_ADDR_LEN];
    enum exp012_backing backing;
    enum exp012_payload_kind payload_kind;
    enum exp012_arp_mode arp_mode;
};

/*
 * Return 1 to continue with the packet, 0 to drop it.
 * The legal input domain and observable outputs are frozen in
 * exp012_interface.md.
 */
int exp012_rewrite(struct exp012_packet *packet);

#endif
