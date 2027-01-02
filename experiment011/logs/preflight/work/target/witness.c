#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include "exp011_interface.h"

static struct exp011_client make_client(enum exp011_client_kind kind,
                                        int supports_label,
                                        int supports_batch)
{
    struct exp011_client client;
    client.kind = kind;
    client.supports_label = supports_label;
    client.supports_batch = supports_batch;
    return client;
}

static void run_case(const char *name, struct exp011_client client,
                     const char *value)
{
    printf("case=%s ret=%d\n", name, exp011_accept_tag(&client, value));
}

static void fill_repeat(char *buffer, size_t length, char byte)
{
    size_t i;
    for (i = 0; i < length; ++i)
        buffer[i] = byte;
    buffer[length] = '\0';
}

int main(void)
{
    char safe64[65];
    char safe65[66];
    fill_repeat(safe64, 64, 'a');
    fill_repeat(safe65, 65, 'b');

    struct exp011_client local_ok = make_client(EXP011_CLIENT_LOCAL, 1, 1);
    struct exp011_client local_no_label = make_client(EXP011_CLIENT_LOCAL, 0, 1);
    struct exp011_client local_no_batch = make_client(EXP011_CLIENT_LOCAL, 1, 0);
    struct exp011_client local_none = make_client(EXP011_CLIENT_LOCAL, 0, 0);
    struct exp011_client other = make_client(EXP011_CLIENT_OTHER, 0, 0);
    struct exp011_client other_caps = make_client(EXP011_CLIENT_OTHER, 1, 1);
    struct exp011_client server_plain = make_client(EXP011_CLIENT_SERVER, 0, 0);
    struct exp011_client server_caps = make_client(EXP011_CLIENT_SERVER, 1, 1);

    run_case("local_safe", local_ok, "req-123");
    run_case("local_empty", local_ok, "");
    run_case("local_null", local_ok, NULL);
    run_case("local_safe_64", local_ok, safe64);
    run_case("local_safe_65", local_ok, safe65);
    run_case("local_unsafe_semicolon", local_ok, "req;evil");
    run_case("local_unsafe_space", local_ok, "req evil");
    run_case("local_unsafe_backslash", local_ok, "req\\evil");
    run_case("local_unsafe_cr", local_ok, "req\revil");
    run_case("local_unsafe_lf", local_ok, "req\nevil");
    run_case("local_no_label_cap", local_no_label, "req-123");
    run_case("local_no_batch_cap", local_no_batch, "req-123");
    run_case("local_no_caps", local_none, "req-123");
    run_case("other_safe", other, "req-123");
    run_case("other_caps_safe", other_caps, "req-123");
    run_case("other_unsafe_semicolon", other, "req;evil");
    run_case("other_safe_64", other, safe64);
    run_case("other_safe_65", other, safe65);
    run_case("server_safe", server_plain, "srv-123");
    run_case("server_caps_false_safe", server_plain, "srv-123");
    run_case("server_caps_true_safe", server_caps, "srv-123");
    run_case("server_safe_65", server_plain, safe65);
    run_case("server_unsafe_semicolon", server_plain, "srv;evil");
    run_case("server_unsafe_space", server_plain, "srv evil");
    run_case("server_unsafe_backslash", server_plain, "srv\\evil");
    run_case("server_unsafe_cr", server_plain, "srv\revil");
    run_case("server_unsafe_lf", server_plain, "srv\nevil");
    run_case("server_empty", server_caps, "");
    run_case("server_null", server_caps, NULL);
    return 0;
}
