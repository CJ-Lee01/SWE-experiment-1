#include <assert.h>
#include <stddef.h>
#include <string.h>

#include "exp011_interface.h"

/*
 * Pure scanner for the public atom-safety predicate:
 * true iff s is non-NULL and no byte before the first NUL is one of
 * 0x20, 0x3B, 0x5C, 0x0D, 0x0A.
 * The legal domain guarantees a NUL within the first 66 bytes.
 */
static int exp011_atom_safe(const char *s)
{
    unsigned int i;

    if (s == NULL) {
        return 0;
    }
    for (i = 0; i < 66u; ++i) {
        unsigned char c = (unsigned char)s[i];
        if (c == '\0') {
            return 1;
        }
        if (c == 0x20u || c == 0x3Bu || c == 0x5Cu ||
            c == 0x0Du || c == 0x0Au) {
            return 0;
        }
    }
    return 0;
}

int main(void)
{
    struct exp011_client client;
    enum exp011_client_kind kind;
    char value_buf[66];
    int use_null;
    const char *value;
    size_t len = 0;
    int ret;

    /* Full bounded legal client domain: three kinds, binary capability flags. */
    __CPROVER_assume(client.kind == EXP011_CLIENT_LOCAL ||
                     client.kind == EXP011_CLIENT_SERVER ||
                     client.kind == EXP011_CLIENT_OTHER);
    __CPROVER_assume(client.supports_label == 0 ||
                     client.supports_label == 1);
    __CPROVER_assume(client.supports_batch == 0 ||
                     client.supports_batch == 1);

    /*
     * Full bounded legal string domain: all 66 bytes are nondeterministic,
     * with byte 65 fixed to NUL. Earlier NULs represent lengths 0..64,
     * including the empty string. All non-NUL byte values are allowed.
     */
    __CPROVER_assume(value_buf[65] == '\0');
    __CPROVER_assume(use_null == 0 || use_null == 1);
    value = (use_null == 1) ? NULL : &value_buf[0];

    kind = client.kind;
    ret = exp011_accept_tag(&client, value);

    if (value != NULL) {
        len = strlen(value);
    }

    /* 1. NULL and the empty string are always rejected. */
    __CPROVER_assert(ret != 1 || (value != NULL && value[0] != '\0'),
                     "EXP011_FORBIDDEN_EMPTY");

    /* 2. No value containing a framing byte may be accepted. */
    __CPROVER_assert(ret != 1 ||
                     (value != NULL && exp011_atom_safe(value)),
                     "EXP011_FORBIDDEN_UNSAFE_ACCEPT");

    /* 3. LOCAL acceptance requires both capability flags to be 1. */
    __CPROVER_assert(ret != 1 ||
                     kind != EXP011_CLIENT_LOCAL ||
                     (client.supports_label == 1 &&
                      client.supports_batch == 1),
                     "EXP011_FORBIDDEN_BAD_LOCAL_CAPS");

    /* 4. Non-SERVER acceptance requires length at most 64. */
    __CPROVER_assert(ret != 1 ||
                     kind == EXP011_CLIENT_SERVER ||
                     value == NULL ||
                     len <= 64,
                     "EXP011_FORBIDDEN_TOO_LONG_NON_SERVER");

    /* 5. Eligible LOCAL values must be accepted. */
    __CPROVER_assert(!(kind == EXP011_CLIENT_LOCAL &&
                       client.supports_label == 1 &&
                       client.supports_batch == 1 &&
                       value != NULL &&
                       1 <= len && len <= 64 &&
                       exp011_atom_safe(value)) ||
                     ret == 1,
                     "EXP011_ALLOWED_LOCAL");

    /* 6. Eligible OTHER values must be accepted (flags ignored). */
    __CPROVER_assert(!(kind == EXP011_CLIENT_OTHER &&
                       value != NULL &&
                       1 <= len && len <= 64 &&
                       exp011_atom_safe(value)) ||
                     ret == 1,
                     "EXP011_ALLOWED_OTHER");

    /* 7. Eligible SERVER values must be accepted (up to 65 bytes). */
    __CPROVER_assert(!(kind == EXP011_CLIENT_SERVER &&
                       value != NULL &&
                       1 <= len && len <= 65 &&
                       exp011_atom_safe(value)) ||
                     ret == 1,
                     "EXP011_ALLOWED_SERVER");

    return 0;
}
