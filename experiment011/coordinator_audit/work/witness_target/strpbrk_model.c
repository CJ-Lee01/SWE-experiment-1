#include <stddef.h>

/*
 * Exact behavioral model of C strpbrk for CBMC, which otherwise leaves the
 * library call without a body. This does not alter the upstream function.
 */
char *strpbrk(const char *s, const char *accept)
{
    const char *cursor = s;
    while (*cursor != '\0') {
        const char *candidate = accept;
        while (*candidate != '\0') {
            if (*cursor == *candidate)
                return (char *)cursor;
            ++candidate;
        }
        ++cursor;
    }
    return NULL;
}
