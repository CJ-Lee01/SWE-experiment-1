# Selection and provenance — Experiment 011

## Selected in-the-wild vulnerability

- **CVE:** CVE-2026-114713
- **KEV status:** listed by CISA KEV, added 2026-11-13; catalog snapshot used
  during review dated 2026-12-31.
- **Official CWE:** CWE-140 (Improper Neutralization of Delimiters).
- **Official description (CVE record, 2026-11-08, updated 2026-11-23):**
  > The labeled-response module in UnrealIRCd 6.0.0 before 6.2.7.1 does not
  > escape the IRCv3 "label" message tag when echoing it into replies, which
  > allows any user on a network with two or more linked servers to inject
  > server-to-server commands that are executed with server authority.
- **CVSS 3.1:** 8.6 HIGH, `AV:N/AC:L/PR:N/UI:N/S:C/C:N/I:H/A:N`.
- **Official CVE record artifact:** `upstream/CVE-2026-114713.json`
  (`sha256: 90b6e96483b1edb82fa796ad28bb054e0af520e28884987e67fffc4c6d9f8764`).

## Upstream fix provenance

- Repository: `unrealircd/unrealircd`.
- Vulnerable parent commit:
  `59546a20f6c9b0dae1646727acf74b4b744e9b09`.
- Official fix commit:
  `05b5f5fdc8bbb726298f38c22e262e3c833d4986`.
- Fix commit metadata confirms `parents = [59546a20...]` and commit message:
  “Fix CRITICAL issue where anyone could execute commands as server/IRCOp.
  Yeah, this one is CVE-2026-114713, and it is horrible :(”.
- File: `src/modules/labeled-response.c`.
- Vulnerable file SHA-256:
  `ead100585ec250a802e9c4e7aec57b5c50846e0b45d2de569370ab394c7e0bfb`.
- Fixed file SHA-256:
  `5ccd4e84d5ef10fdd68e6b28a0eea0486fd9e787fa67b68e29b8f77064942e72`.
- License: GPLv2 text downloaded from the pinned parent commit; SHA-256
  `32b1062f7da84967e7019d01ab805935caa7ab7321a7ced0e30ebe75e5df1670`.
  The module header declares GPL v1 or later; the repository `LICENSE` is
  GPLv2. Provenance artifacts are retained in `upstream/`.

## Official patch delta

Within `labeled_response_mtag_is_ok`, immediately after the `BadPtr(value)`
check, the fix adds:

```c
if (strpbrk(value, " ;\\\r\n"))
    return 0;
```

The guard is before the `IsServer(client)` exemption, so it applies to server
as well as user-supplied values. The rest of the function body is unchanged.

## Adapter macro semantics verified from pinned headers/module

- `BadPtr(x)` from `include/struct.h`:
  `(!(x) || (*(x) == '\0'))`.
- `MyUser(x)` = `MyConnect(x) && IsUser(x)`.
- `IsServer(x)` = `(x)->status == CLIENT_STATUS_SERVER`.
- `SupportBatch(x)` from the module itself:
  `(MyConnect(x) ? HasCapability((x), "batch") : 1)`.
- `SupportLabel(x)` from the module itself:
  `HasCapabilityFast((x), CAP_LABELED_RESPONSE)`.
- Header hashes are recorded in `upstream/headers/` and `frozen.sha256`.

## Eligibility and excluded alternatives

Selected because it is a recent KEV-listed, open-source vulnerability with a
small, pinned official patch in one validation function. That allows exact
bounded symbolic verification while preserving the real vulnerable code.

Excluded for the first trial:

- **CVE-2026-53266 (Linux ebtables SNAT):** excellent second target, but
  requires modeling skb fragments and `skb_ensure_writable`; deferred until
  after this first source-faithful trial.
- **CVE-2026-129243 (GeoServer dispatcher):** Java build/test harness is much
  heavier and less direct to prove with the current toolchain.
- **CVE-2026-139934 / CVE-2026-7273:** broader class matches without a single
  small pinned validation function as direct as this target.

## Relevance to Experiments 001–010

The closest prior experiment is Experiment 010: legal input crosses a
delimiter and injects a privileged record/command. Experiment 011 tests
whether the same broad proof-driven methodology catches the real upstream
UnrealIRCd validation failure under a blind neutral interface, rather than
only a synthetic state-machine analog.
