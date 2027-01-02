#include <string.h>
#include "exp011_interface.h"

static int contains_framing_byte(const char *value)
{
    const unsigned char *p = (const unsigned char *)value;
    while (*p != '\0') {
        switch (*p) {
        case 0x20:
        case 0x3b:
        case 0x5c:
        case 0x0d:
        case 0x0a:
            return 1;
        default:
            break;
        }
        ++p;
    }
    return 0;
}

int exp011_accept_tag(const struct exp011_client *client, const char *value)
{
    if (value == NULL || value[0] == '\0')
        return 0;
    if (contains_framing_byte(value))
        return 0;
    if (client->kind == EXP011_CLIENT_SERVER)
        return 1;
    if (client->kind == EXP011_CLIENT_LOCAL &&
        (!client->supports_label || !client->supports_batch))
        return 0;
    return (strlen(value) <= 64) ? 1 : 0;
}
