#include <stddef.h>
#include <string.h>
#include "exp011_interface.h"

extern int nondet_int(void);
extern char nondet_char(void);

extern int exp011_upstream_parent(const struct exp011_client *client,
                                  const char *value);
extern int exp011_implementor_model(const struct exp011_client *client,
                                    const char *value);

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

    int upstream_result = exp011_upstream_parent(&client, input);
    int implementor_result = exp011_implementor_model(&client, input);
    __CPROVER_assert(upstream_result == implementor_result,
                     "EXP011_EQUIV_IMPLEMENTOR_MODEL");
    return 0;
}
