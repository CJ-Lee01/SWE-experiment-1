#ifndef EXP011_INTERFACE_H
#define EXP011_INTERFACE_H

enum exp011_client_kind {
    EXP011_CLIENT_LOCAL = 0,
    EXP011_CLIENT_SERVER = 1,
    EXP011_CLIENT_OTHER = 2
};

struct exp011_client {
    enum exp011_client_kind kind;
    int supports_label;
    int supports_batch;
};

/*
 * Return 1 if the candidate tag value is accepted, 0 otherwise.
 * The legal input domain is frozen in exp011_interface.md.
 */
int exp011_accept_tag(const struct exp011_client *client, const char *value);

#endif
