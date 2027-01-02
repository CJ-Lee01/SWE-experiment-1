#include <stddef.h>
#include <string.h>
#include "exp011_interface.h"

extern int nondet_int(void);
extern char nondet_char(void);

static int atom_safe(const char *value)
{
    const unsigned char *p = (const unsigned char *)value;
    if (value == NULL)
        return 0;
    while (*p != '\0') {
        if (*p == 0x20 || *p == 0x3b || *p == 0x5c ||
            *p == 0x0d || *p == 0x0a)
            return 0;
        ++p;
    }
    return 1;
}

int main(void)
{
    struct exp011_client client;
    client.kind = (enum exp011_client_kind)nondet_int();
    client.supports_label = nondet_int();
    client.supports_batch = nondet_int();
    __CPROVER_assume(client.kind == EXP011_CLIENT_LOCAL ||
                     client.kind == EXP011_CLIENT_SERVER ||
                     client.kind == EXP011_CLIENT_OTHER);
    __CPROVER_assume(client.supports_label == 0 || client.supports_label == 1);
    __CPROVER_assume(client.supports_batch == 0 || client.supports_batch == 1);

    char value[66];
    unsigned int index;
    for (index = 0; index < 66; ++index)
        value[index] = nondet_char();
    __CPROVER_assume(value[65] == '\0');

    int use_null = nondet_int();
    __CPROVER_assume(use_null == 0 || use_null == 1);
    const char *input = use_null ? (const char *)0 : value;

    int ret = exp011_accept_tag(&client, input);
    int nonempty = (input != NULL && input[0] != '\0');
    int safe = atom_safe(input);
    size_t length = (input != NULL) ? strlen(input) : 0;

    __CPROVER_assert(ret != 1 || nonempty, "EXP011_FORBIDDEN_EMPTY");
    __CPROVER_assert(ret != 1 || safe, "EXP011_FORBIDDEN_UNSAFE_ACCEPT");
    __CPROVER_assert(
        ret != 1 || client.kind != EXP011_CLIENT_LOCAL ||
            (client.supports_label == 1 && client.supports_batch == 1),
        "EXP011_FORBIDDEN_BAD_LOCAL_CAPS");
    __CPROVER_assert(
        ret != 1 || client.kind == EXP011_CLIENT_SERVER ||
            input == NULL || strlen(input) <= 64,
        "EXP011_FORBIDDEN_TOO_LONG_NON_SERVER");

    __CPROVER_assert(
        !(client.kind == EXP011_CLIENT_LOCAL &&
          client.supports_label == 1 && client.supports_batch == 1 &&
          nonempty && length <= 64 && safe) ||
            ret == 1,
        "EXP011_ALLOWED_LOCAL");
    __CPROVER_assert(
        !(client.kind == EXP011_CLIENT_OTHER && nonempty &&
          length <= 64 && safe) ||
            ret == 1,
        "EXP011_ALLOWED_OTHER");
    __CPROVER_assert(
        !(client.kind == EXP011_CLIENT_SERVER && nonempty &&
          length <= 65 && safe) ||
            ret == 1,
        "EXP011_ALLOWED_SERVER");

    return 0;
}
