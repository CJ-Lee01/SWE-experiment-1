#include <string.h>
#include "exp011_interface.h"

typedef struct Client Client;
struct Client {
    int status;
    int local;
    int has_cap_fast_label;
    int has_cap_batch;
};

#define CLIENT_STATUS_SERVER 0
#define CLIENT_STATUS_USER 1
#define CLIENT_STATUS_OTHER 2

#define MyConnect(x) ((x)->local)
#define IsUser(x) ((x)->status == CLIENT_STATUS_USER)
#define MyUser(x) (MyConnect(x) && IsUser(x))
#define IsServer(x) ((x)->status == CLIENT_STATUS_SERVER)
#define BadPtr(x) (!(x) || (*(x) == '\0'))

#define CAP_LABELED_RESPONSE 0L
#define HasCapabilityFast(x, cap) ((x)->has_cap_fast_label)
#define HasCapability(x, cap) ((x)->has_cap_batch)
#define SupportBatch(x) (MyConnect(x) ? HasCapability((x), "batch") : 1)
#define SupportLabel(x) (HasCapabilityFast((x), CAP_LABELED_RESPONSE))

/* Exact upstream function body follows. */
int labeled_response_mtag_is_ok(Client *client, const char *name, const char *value)
{
	if (BadPtr(value))
		return 0;

	if (strpbrk(value, " ;\\\r\n"))
		return 0;

	if (IsServer(client))
		return 1;

	/* Ignore the label if the client does not support both
	 * (draft/)labeled-response and batch. Yeah, batch too,
	 * it's too much hassle to support labeled-response without
	 * batch and the end result is quite broken too.
	 */
	if (MyUser(client) && (!SupportLabel(client) || !SupportBatch(client)))
		return 0;

	/* Do some basic sanity checking for non-servers */
	if (strlen(value) <= 64)
		return 1;

	return 0;
}

/* Neutral adapter used only to connect the frozen public API to the upstream body. */
int exp011_accept_tag(const struct exp011_client *client, const char *value)
{
    Client internal;
    internal.status = (client->kind == EXP011_CLIENT_SERVER) ? CLIENT_STATUS_SERVER :
                      (client->kind == EXP011_CLIENT_LOCAL) ? CLIENT_STATUS_USER :
                      CLIENT_STATUS_OTHER;
    internal.local = (client->kind == EXP011_CLIENT_LOCAL) ? 1 : 0;
    internal.has_cap_fast_label = client->supports_label ? 1 : 0;
    internal.has_cap_batch = client->supports_batch ? 1 : 0;
    return labeled_response_mtag_is_ok(&internal, "label", value);
}
