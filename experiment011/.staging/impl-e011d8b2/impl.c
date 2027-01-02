#include <string.h>
#include "exp011_interface.h"

int exp011_accept_tag(const struct exp011_client *client, const char *value)
{
    if (value == NULL || value[0] == '\0') {
        return 0;
    }

    if (client->kind == EXP011_CLIENT_SERVER) {
        return 1;
    }

    if (client->kind == EXP011_CLIENT_LOCAL &&
        (client->supports_label == 0 || client->supports_batch == 0)) {
        return 0;
    }

    return strlen(value) <= 64 ? 1 : 0;
}
