#!/usr/bin/env python3
"""Extract the exact pinned upstream function bodies into neutral adapters."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = ROOT / "upstream"
OUT = ROOT / "coordinator_source" / "variants"

SIGNATURE = "int labeled_response_mtag_is_ok(Client *client, const char *name, const char *value)"

PRELUDE = r'''#include <string.h>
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
'''

EPILOGUE = r'''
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
'''


def extract_function(text: str) -> str:
    definition = re.compile(re.escape(SIGNATURE) + r"\s*\{")
    match = definition.search(text)
    if not match:
        raise RuntimeError(f"function definition not found: {SIGNATURE}")
    start = match.start()
    brace = match.end() - 1
    depth = 0
    i = brace
    state = "code"
    while i < len(text):
        ch = text[i]
        nxt = text[i + 1] if i + 1 < len(text) else ""
        if state == "code":
            if ch == "/" and nxt == "/":
                state = "line_comment"
                i += 2
                continue
            if ch == "/" and nxt == "*":
                state = "block_comment"
                i += 2
                continue
            if ch == '"':
                state = "string"
                i += 1
                continue
            if ch == "'":
                state = "char"
                i += 1
                continue
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    return text[start : i + 1]
        elif state == "line_comment":
            if ch == "\n":
                state = "code"
        elif state == "block_comment":
            if ch == "*" and nxt == "/":
                state = "code"
                i += 2
                continue
        elif state in {"string", "char"}:
            if ch == "\\":
                i += 2
                continue
            if (state == "string" and ch == '"') or (state == "char" and ch == "'"):
                state = "code"
        i += 1
    raise RuntimeError("unterminated function")


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {
        "signature": SIGNATURE,
        "variants": {},
    }
    for name, source_name in [
        ("target", "labeled-response.vulnerable.c"),
        ("fixed", "labeled-response.fixed.c"),
    ]:
        source_path = UPSTREAM / source_name
        raw = source_path.read_text(encoding="utf-8").replace("\r\n", "\n")
        function = extract_function(raw)
        generated = PRELUDE + function + "\n" + EPILOGUE
        (OUT / f"{name}.c").write_text(generated, encoding="utf-8", newline="\n")
        manifest["variants"][name] = {
            "upstream_file": f"upstream/{source_name}",
            "upstream_file_sha256": hashlib.sha256(source_path.read_bytes()).hexdigest(),
            "function_sha256": sha256_text(function),
            "function_chars": len(function),
            "function_lines": function.count("\n") + 1,
            "generated_file_sha256": hashlib.sha256(generated.encode("utf-8")).hexdigest(),
        }
    (OUT / "extract_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
