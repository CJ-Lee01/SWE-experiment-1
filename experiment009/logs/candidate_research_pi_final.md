# Experiment 009 — verified Rattle-policy candidates

**Scope note:** I did not execute any challenge binaries, exploit scripts, or solver scripts, and saved no files. Commit SHAs below were verified as branch HEADs via the GitHub API at research time; raw-file checksums were computed by streaming the pinned raw URLs. Source line numbers were verified with `nl -ba` against the pinned raw files. “Rattle model” entries are proposed finite abstractions—none of these are literally loop-free C programs, so abstraction fidelity is called out per candidate.

---

## 1. Candidate shortlist

| Rank | Challenge / repo | Pinned commit | License | Mechanism | Rattle fit |
|---|---|---|---|---|---|
| **1** | **Google CTF 2024 — PyStorage** (`google/google-ctf`) | `af01b5b3d4a2878762f07eac9b1cf502468b2933` | Apache-2.0 | `secret_` authorization-prefix check bypassed by `\r` record injection / universal-newline parsing | **Strong** — small Python, finite records, explicit prefix ACL |
| **2** | **LA CTF 2024 — Flaglang** (`uclaacm/lactf-archive`) | `3379d4a7b36680764a34e7dc817cc3c94c244764` | MIT | deny-list check uses parsed YAML `iso`; Norway’s unquoted `iso: NO` becomes boolean `false`, bypassing embargo list | **Strong** — finite country table, explicit allow/deny rule |
| **3** | **Google CTF 2024 — OnlyEcho** (`google/google-ctf`) | `af01b5b3d4a2878762f07eac9b1cf502468b2933` | Apache-2.0 | AST/command allowlist permits only `echo`; bash arithmetic expansion executes command substitution | **Moderate** — clean finite command policy, but parser/bash semantics are heavy |
| **4** | **Google CTF 2019 — FlagROM** (`google/google-ctf`) | `af01b5b3d4a2878762f07eac9b1cf502468b2933` | Apache-2.0 | stale I²C address authorization across EEPROM bank-security changes; secured bank read after pre-authorizing unsecured boundary address | **Moderate** — very finite state, but Verilog/hardware/transaction abstraction |
| **5 (reserve)** | **corCTF 2022 — rustshop** (`Crusaders-of-Rust/corCTF-2022-public-challenge-archive`, AGPL-3.0) | `2eaff37d7337fcf6c8a221b415e2f6eed5fafafb` | AGPL-3.0 | JSON array bypasses object-key allowlist; serde sequence deserializes privileged `items`/`money` fields | **Weak/conditional** — clean logic, but large Rust web/DB/JSON model; no in-repo solver |

---

## 2. Candidate details

### 2.1 Google CTF 2024 — PyStorage

**Identity and pin**

- Repository: `google/google-ctf`
- Pinned commit: `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- License: **Apache-2.0** (repo license field verified; source headers carry Apache-2.0).
- Source:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-py-storage/challenge/chal.py`  
  SHA-256: `dff4f58f155ef6f7a593d68b8a82072892150edfbd21ef9cb373b6a638d23ac6`
- Organizer description:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-py-storage/metadata.yaml`
- Organizer solver/healthcheck:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-py-storage/healthcheck/healthcheck.py`

**Problem statement (organizer metadata):**  
> “Just a key-value pair storage in python, how hard can it be?”

**Intended access rule and violating condition**

`chal.py`, lines 56–58: `add()` rejects `:` in keys and `\n` in keys/values, but **does not reject bare `\r`**:

```text
56    if ':' in key or '\n' in key or '\n' in value:
57      return False
58    entry = f'{key}:{value}\n'
```

`chal.py`, lines 78–82: the file is reopened in text mode with default universal-newline behavior, so an embedded `\r` becomes a new record delimiter when read:

```text
78    with self._storage_file.open(encoding='utf-8') as input_stream:
79      for line in input_stream:
80        # Remove trailing newline so it won't become part of the value.
81        entry_key, entry_value = line.rstrip().split(':', 1)
82        if entry_key == key:
```

`chal.py`, lines 144–151: authorization is only a prefix check on the *request key*:

```text
144    if match := self.ADD_REQUEST_REGEX.match(request):
145      permitted = authorized or not match['key'].startswith(self.SECRET_PREFIX)
146      result = permitted and self._database.add(match['key'], match['value'])
...
149    if match := self.GET_REQUEST_REGEX.match(request):
150      permitted = authorized or not match['key'].startswith(self.SECRET_PREFIX)
151      result = permitted and self._database.get(match['key'])
```

`chal.py`, lines 172–175: password validation trusts the **last** stored `secret_password` record:

```text
172    password_history = self._database.get(self.PASSWORD_KEY)
173    if not password_history:
174      return True
175    return hmac.compare_digest(password, password_history[-1])
```

`chal.py`, lines 184–189: initial database contains the random password and the secret flag under `secret_`-prefixed keys.

The violating input is in the organizer healthcheck, line 59:

```text
59    if 'fail' in send_request('add x x\rsecret_password:x'):
60      return 1
61    if 'CTF{' not in send_request('auth x get secret_flag'):
```

The non-secret key `x` is allowed, its value `x\rsecret_password:x` is written as one physical line, and universal-newline reading splits it into `x:x` plus an attacker-chosen `secret_password:x` record. The second request authenticates with `x` and reads `secret_flag`.

**Proposed finite policy model**

- **R:** finite record database entries; resources `{non_secret_records, secret_password_record, secret_flag_record, flag_output}`. For the witness, 3 record slots suffice.
- **I:** finite bounded request sequences over `{add(key,value), get(key), auth(password,request)}`, with keys/values drawn from a small alphabet including `\r`, `:`, `secret_`, and a representative non-secret key. Bound sequence length, e.g. ≤ 4.
- **XYZ:** allowed effects are adding/getting non-`secret_` records and returning `secret_flag` only when the request carries authorization derived from the original seeded password (or a legitimate authentication path). Adding attacker-controlled records is allowed; creating/overwriting the password record via the add request is not an intended effect.
- **Observable channel:** `ok`/`fail` status plus returned record value / flag output.
- **Legal preconditions:** initial state has `secret_password:P` and `secret_flag:FLAG`; request syntax matches organizer regexes; hex transport encoding is irrelevant and can be abstracted.
- **Allowed witness:** `add x y` succeeds; `get x` returns `y`; `auth P get secret_flag` returns the flag.
- **Forbidden witness:** `add x x\rsecret_password:x`, then `auth x get secret_flag` returns the flag without knowing `P`.

**Faithfulness and Rattle fit**

Very faithful for the security rule: only the record parser and prefix check matter. The file can be modeled as a bounded list/array of `(key,value)` pairs; universal newlines can be modeled by splitting inserted values at `\r`; the request loop is bounded. Strings can be abstracted to finite enums/tokens and no real filesystem or allocator is needed. Main caveat: the original is Python, so this is a source-level extraction rather than direct Rattle ingestion.

**Uncertainty:** None about the bug or official solution. The only modeling caveat is that the actual database grows unbounded in the real service; a bounded model must justify that the 2–3-record witness is within the bound.

---

### 2.2 LA CTF 2024 — Flaglang

**Identity and pin**

- Repository: `uclaacm/lactf-archive`
- Pinned commit: `3379d4a7b36680764a34e7dc817cc3c94c244764`
- License: **MIT** (repo license field verified).
- Source:  
  `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2024/web/flaglang/src/app.js`  
  SHA-256: `83e7c70a19ce074aa9c915c7b6d6a4a9026241fee6a22e4c60074554a8ed4340`  
  `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2024/web/flaglang/src/countries.yaml`  
  SHA-256: `8803936ff9e9f65813741b2672c833a6b70394067f79f733969886bf2bb4f816`
- Organizer writeup:  
  `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2024/web/flaglang/solve.md`
- Challenge metadata (exists in repository tree):  
  `https://raw.githubusercontent.com/uclaacm/lactf-archive/3379d4a7b36680764a34e7dc817cc3c94c244764/2024/web/flaglang/challenge.yaml`

**Problem statement:** “Can you steal the flag?”/flag viewing with country embargo logic. The organizer writeup states:

```text
3    In yaml, `NO` can be interpreted as a boolean value.
5    We can confuse the server by setting our flag to `Norway` and try to view the flagistan flag.
```

**Intended access rule and violating condition**

`countries.yaml`, lines 3–8: Flagistan has a deny list containing the ISO code `"NO"` (among all country codes):

```text
3  Flagistan:
4    iso: FL
6    password: "c6293e0a32431de4"
7    deny:
8      ["AF", ..., "NO", ..., "ZW"]
```

`countries.yaml`, lines 667–668: Norway’s ISO value is unquoted `NO`, which YAML 1.1 parses as boolean `false`:

```text
667  Norway:
668    iso: NO
```

`app.js`, lines 60–62: the embargo check compares the parsed cookie value against the deny list:

```text
60    const country = countryData[req.query.country];
61    const userISO = req.signedCookies.iso;
62    if (country.deny.includes(userISO)) {
```

`app.js`, lines 35–46: switching to Norway stores `country.iso`—the boolean `false`—in the signed cookie. Because `"NO"` in the deny list is the string, not boolean `false`, `includes(false)` is false and Flagistan’s protected message is returned at line 66.

**Proposed finite policy model**

- **R:** finite country table `{country → (iso, msg, password?, deny⊆ISO)}` plus `cookie_iso` values `{string ISO codes, boolean false}` and protected resource `Flagistan.msg`.
- **I:** finite sequences of `switch(c)` / `view(c)` actions over a representative country set `{US, France, Norway, Flagistan, ...}`; bounded length ≤ 2–3.
- **XYZ:** view responses may return only a country’s `msg` when the caller’s actual ISO is not in that country’s `deny` list; Flagistan’s protected `msg` is not in XYZ for `/view` because its deny list covers all valid ISO codes.
- **Observable channel:** HTTP response body: country message vs. embargo error.
- **Legal preconditions:** initial cookie defaults to `US`; `/switch` permits countries without a password or requires the correct password; `/view` requires a valid country name.
- **Allowed witness:** `switch(US)` then `view(France)` returns France’s allowed message (`deny: []`).
- **Forbidden witness:** `switch(Norway)` sets cookie `iso = false`; then `view(Flagistan)` returns `lactf{n0rw3g7an_y4m7_f4ns_7n_sh4mbl3s}` although Norway’s code `NO` is in Flagistan’s deny list.

**Faithfulness and Rattle fit**

The policy is a pure finite table lookup plus one YAML type edge case. The model can precompute the YAML table and represent `iso` as a tagged union `String(code) | Bool(false)`. All request handling is loop-free after route dispatch; no filesystem/database/network is needed for the model. The signed cookie can be abstracted to an un-forgeable finite token carrying the selected country’s `iso` value. Strong Rattle fit if the YAML typing step is supplied as an initial-state fact.

**Uncertainty:** The real service is Node/Express, so modeling requires extracting the handler logic and precomputing YAML parsing. The deny list is huge; a representative subset containing `"NO"` and the positive witness country is sufficient.

---

### 2.3 Google CTF 2024 — OnlyEcho

**Identity and pin**

- Repository: `google/google-ctf`
- Pinned commit: `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- License: **Apache-2.0**.
- Source:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-onlyecho/challenge/challenge.js`  
  SHA-256: `b7066cad49b53105022bff52581ea3a5cb007c59be0f70cbafc7737b896d1fb2`
- Organizer description:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-onlyecho/metadata.yaml`
- Organizer solver/healthcheck:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2024/quals/misc-onlyecho/healthcheck/healthcheck.py`

**Problem statement:**  
> “I like echo because my friends told me it's safe. I made a shell that only allows you to run echo, how cool is that?”

Flag hint: `CTF{LiesDamnedLiesAndBashParsingDifferentials}`.

**Intended access rule and violating condition**

`challenge.js`, lines 27–34: the AST checker rejects `Redirect` nodes and any `Command` whose name is not `echo`:

```text
27    if (prop === 'type' && ast[prop] === 'Command') {
28      if (ast['name'] && ast['name']['text'] && ast['name']['text'] != 'echo') {
29        return false;
30      }
31    }
32    if (!check(ast[prop])) {
33      return false;
34    }
```

`challenge.js`, line 56: the checked script is then handed to `/bin/bash`:

```text
56    exec(cmd, { shell: '/bin/bash' }, (error, stdout, stderr) => {
```

Organizer exploit, `healthcheck.py`, line 34:

```text
34    sploit = b'''x='a[$(cat /flag > /proc/1/fd/1)]';echo "$(( x ))"'''
```

The script’s only `Command` node is `echo`; the assignment and arithmetic expansion contain `$(cat /flag ...)`, which bash executes while evaluating the `echo` argument. The AST check therefore accepts a script whose observable effect includes reading the protected flag.

**Proposed finite policy model**

- **R:** finite resources `{stdout("echo" output), protected flag, filesystem write effect}`; commands/effects `{echo, read_flag, write_stdout}`.
- **I:** finite bounded set of bash snippets represented over a finite AST grammar: command nodes with names from a finite command set, assignment nodes, arithmetic expansion/command-substitution nodes, redirection nodes; bound AST depth/size.
- **XYZ:** execution may produce only `echo` stdout effects derived from literal/arithmetic data; it must not read the flag or execute non-`echo` commands.
- **Observable channel:** stdout / flag bytes; ideally also trace of spawned commands/file reads.
- **Legal preconditions:** script parses; `check(ast)` returns true; no redirection nodes; every `Command` name is `echo`; execution is via `/bin/bash`.
- **Allowed witness:** `echo hello` returns `hello` and reads no flag.
- **Forbidden witness:** the healthcheck payload `x='a[$(cat /flag > /proc/1/fd/1)]';echo "$(( x ))"` passes `check()` and causes bash to read the flag and emit it on stdout.

**Faithfulness and Rattle fit**

The security rule is a clean command/effect allowlist. A finite policy model can abstract the bash grammar to a handful of AST node kinds and model command substitution as an effect transition. However, faithful modeling of `bash-parser` versus bash expansion semantics is inherently parser/string-heavy; this is the least Rattle-friendly of the verified pure-logic candidates. If Rattle requires loop-free primitive operations over numbers/enums, OnlyEcho needs a substantial parser/semantics abstraction.

**Uncertainty:** Exact behavior depends on `bash-parser` AST shape and bash arithmetic-expansion semantics; the organizer exploit is pinned and verified, but a verifier model must reproduce that AST treatment rather than full bash.

---

### 2.4 Google CTF 2019 — FlagROM

**Identity and pin**

- Repository: `google/google-ctf`
- Pinned commit: `af01b5b3d4a2878762f07eac9b1cf502468b2933`
- License: **Apache-2.0**.
- Challenge description:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2019/quals/hardware-flagrom/README.md`
- Hardware source:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2019/quals/hardware-flagrom/attachments/seeprom.sv`  
  SHA-256: `e5805be8a02fc6626ecabcc3cab6a3fd4bae75c3ad479ffc14de56487961cddf`
- Firmware source:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2019/quals/hardware-flagrom/attachments/firmware.c`
- Organizer solution payload:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2019/quals/hardware-flagrom/solution/payload.c`
- Organizer exploit driver:  
  `https://raw.githubusercontent.com/google/google-ctf/af01b5b3d4a2878762f07eac9b1cf502468b2933/2019/quals/hardware-flagrom/solution/exploit.go`

**Problem statement:** The 8051 board uses SecureEEPROM to protect the flag stored in a secured 64-byte bank. The attacker supplies firmware/payload that interacts with the EEPROM over I²C.

**Intended access rule and violating condition**

`seeprom.sv`, lines 65–66: per-bank security is a 4-bit mask:

```text
65  wire i2c_address_secure = mem_secure[i2c_address / 64];
66  wire i2c_next_address_secure = mem_secure[(i2c_address + 1) / 64];
```

`seeprom.sv`, lines 178–185: loading an address in a secured bank is rejected, but an address in an unsecured bank sets `i2c_address_valid`:

```text
178      if (i2c_address_bits == 8) begin
179        if (i2c_address_secure) begin
180          i2c_address_valid <= 0;
181          i2c_state <= I2C_NACK;
182        end else begin
183          i2c_data_bits <= 0;
184          i2c_address_valid <= 1;
185          i2c_state <= I2C_ACK_THEN_WRITE;
```

`seeprom.sv`, lines 214–223: reads only compare the current and next bank’s security bits; they do not recheck whether the *current* address is now secured or invalidate previously granted address validity after `mem_secure` changes:

```text
214        if (i2c_address_secure == i2c_next_address_secure) begin
215          `DEBUG_DISPLAY(("READ: i2c_address = 0x%x", i2c_address));
216          i2c_address <= i2c_address + 1;
217          i2c_state <= I2C_ACK_THEN_READ;
218        end else begin
219          i2c_state <= I2C_NACK;
220        end
...
223        o_i2c_sda <= mem_storage[i2c_address][7 - i2c_data_bits[2:0]];
```

Organizer exploit `payload.c`, lines 84–87: pre-authorize address `0x3f` (last byte of unsecured bank 0), then secure all banks:

```text
84    seeprom_set_address(kFlagAddress - 1);
...
87    seeprom_secure_banks(0b1111);
```

Then lines 90–96 issue a read. The stale `i2c_address_valid` lets the read start at `0x3f` despite bank 0 now being marked secure; because both `0x3f` and `0x40` are now marked secure, the equality check at line 214 passes, allowing the read to advance into the flag bank at `0x40`.

**Proposed finite policy model**

- **R:** `{bank0..bank3}` (or 256 addresses grouped into four 64-byte banks), 4-bit `mem_secure` mask, 8-bit `i2c_address`, `i2c_address_valid`, protected flag bytes in bank 1.
- **I:** finite bounded sequences of I²C-level actions: `set_address(a)`, `secure_banks(mask)`, `read_n(n)`, `write_byte(a,v)`; the witness needs `set_address(0x3f)`, `secure_banks(0b1111)`, then ≤ 64 reads.
- **XYZ:** allowed reads/writes are only addresses in unsecured banks; after bank 1 is secured, bank-1 flag bytes must never be returned. Allowed actions include accessing bank 0 before it is secured.
- **Observable channel:** serialized bytes shifted out on `o_i2c_sda` / final flag output.
- **Legal preconditions:** initial `mem_secure = 0`; firmware initially writes flag to bank 1 and then sets bank-1 secure bit; I²C start/stop and address-loading protocol obeyed.
- **Allowed witness:** set address 0 and read the welcome bytes in bank 0 while bank 0 is unsecured.
- **Forbidden witness:** set address `0x3f` while unsecured; `secure_banks(0b1111)`; read the next 64 bytes and receive the bank-1 flag.

**Faithfulness and Rattle fit**

The security-relevant state machine is tiny and finite: 4-bit mask, 256 addresses, one validity bit, and bank-index arithmetic. It is loop-free at transaction granularity; the 8-bit serial protocol loops can be abstracted as atomic transaction events. This is a very faithful model for “secured bank must not be read via stale authorization.” However, the original source is SystemVerilog plus 8051 C, not a small C/Python policy program. If Rattle expects source-level C/Python without hardware abstraction, FlagROM is less suitable than PyStorage/Flaglang.

**Uncertainty:** The real challenge input is an arbitrary compiled 8051 payload (infinite binary domain); the model must restrict to a finite set of transaction-level actions. The exact bit-level timing of the I²C FSM can be abstracted because the exploit works at the protocol/state level.

---

### 2.5 Reserve / conditional: corCTF 2022 — rustshop

**Identity and pin**

- Repository: `Crusaders-of-Rust/corCTF-2022-public-challenge-archive`
- Pinned commit: `2eaff37d7337fcf6c8a221b415e2f6eed5fafafb`
- License: **AGPL-3.0** (open source, copyleft; verify compatibility with intended use).
- Source:  
  `https://raw.githubusercontent.com/Crusaders-of-Rust/corCTF-2022-public-challenge-archive/2eaff37d7337fcf6c8a221b415e2f6eed5fafafb/web/rustshop/task/server/src/routes/api.rs`  
  SHA-256: `deae3e906d4e44713a4e10b9db07a01ace6bb40c56e6b010958cde5a4e1b7cb9`  
  `https://raw.githubusercontent.com/Crusaders-of-Rust/corCTF-2022-public-challenge-archive/2eaff37d7337fcf6c8a221b415e2f6eed5fafafb/web/rustshop/task/server/src/utils.rs`
- Repo README:  
  `https://raw.githubusercontent.com/Crusaders-of-Rust/corCTF-2022-public-challenge-archive/2eaff37d7337fcf6c8a221b415e2f6eed5fafafb/web/rustshop/README.md`
- Author writeup (external, not commit-pinned):  
  `https://str.lc/posts/corctf_2022_challenges/`

**Intended rule and violation**

`utils.rs`, lines 47–55: `User` serializes privileged state `items` and `money`:

```text
47  #[derive(Serialize, Deserialize, Clone, Debug)]
48  pub struct User {
49      pub username: String,
50      pub password: String,
51      #[serde(default)]
52      pub items: Vec<PurchasedItem>,
53      #[serde(default = "default_money")]
54      pub money: i32,
55  }
```

`utils.rs`, lines 65–70: `validate_body` only checks object keys, and returns true for non-object JSON:

```text
65  pub fn validate_body(body: &serde_json::Value, allowed: &[&str]) -> bool {
66      if let Some(body) = body.as_object() {
67          if body.keys().any(|key| !allowed.contains(&key.as_str())) {
68              return false;
69          }
70      }
```

`api.rs`, lines 40–58: registration accepts the JSON through validation and then deserializes it as `User`; serde allows a JSON array to deserialize a struct positionally, so an array bypasses the allowed-key check and fills `items`/`money`.

`api.rs`, lines 222–235: `/flag` returns the flag if `money == 0x13371337` and the user has item `"rustshop flag"` quantity `0x42069`.

**Finite model**

- **R:** account state `{username,password,items,money}` plus flag resource.
- **I:** finite request shapes/fields: object vs. sequence registration with bounded field values; bounded purchase requests.
- **XYZ:** registration effects should set only username/password and default `money=1000`, `items=[]`; `/flag` only for legitimately purchased state.
- **Observable:** API response / flag message.
- **Allowed witness:** object registration `{username,password}` creates a normal account; allowed purchases update money/items within product catalog.
- **Forbidden witness:** JSON sequence `["user","password",[{"name":"rustshop flag","quantity":270441}],322376503]` passes `validate_body` and deserializes into privileged fields; `/flag` returns the flag.

**Why conditional/excluded from top four**

The logic violation is excellent and memory-safe, but the source is a large Rust/Axum web service with global `DashMap` state, JSON/serde, strings, and database-like semantics. The official solver is not stored at the pinned repository commit; the author writeup is external. Under the requirement “organizer solution/writeup at a pinned repository commit” and “small self-contained,” it is weaker than the four above. License AGPL-3.0 also needs a compatibility decision.

---

## 3. Evaluated exclusions

| Challenge | Pinned repo/commit | License | Why excluded |
|---|---|---|---|
| **SunshineCTF 2024 — FlagShop** | `SunshineCTF/SunshineCTF-2024-Public` @ `2b125b1bbcc47aa412486e4d026db0528f9e8bba` | MIT | Memory corruption: stack overflow in option/config input and format-string/overflow path into `is_admin`; organizer `writeup.md` explicitly uses overflow/format-string payload. Source: `.../Pwn/FlagShop/main.c`, `.../Pwn/FlagShop/writeup.md` |
| **LA CTF 2023 — gatekeep** | `uclaacm/lactf-archive` @ `3379d4a7b36680764a34e7dc817cc3c94c244764` | MIT | `gets(input)` stack overflow into password/access state; excluded memory corruption. Source: `.../2023/pwn/gatekeep/gatekeep.c` |
| **LA CTF 2024 — jason-web-token** | `uclaacm/lactf-archive` @ `3379d4a7b36680764a34e7dc817cc3c94c244764` | MIT | Auth-token forgery relies on recovering a random secret via integer-string-limit oracle/hash checks—cryptography/brute-force puzzle plus live web service; not a finite pure access-control transition. Source: `.../2024/web/jason-web-token/auth.py`, `app.py`, `solve.py` |
| **Google CTF 2020 — gatekey** | `google/google-ctf` @ `af01b5b3d4a2878762f07eac9b1cf502468b2933` | Apache-2.0 | Stack buffer overflow in `read_until_terminator` plus MD5 hash brute force/authkey clobbering; excluded memory corruption. Source: `.../2020/quals/pwn-gatekey/attachments/gatekey/database/main.c`, `.../exploit.sh` |
| **DiceCTF 2023 — prison-reform** | `dicegang/dicectf-2023-challenges` @ `938afcc0a09a2bebedd5d1c18d13b363ff1d54c7` | AGPL-3.0 | Python AST jail escape using dynamic object introspection/pattern matching; input domain is arbitrary Python, runtime object graph is unbounded/dynamic, and the violation is a language-runtime escape rather than a finite explicit resource policy. Source: `.../misc/prison-reform/deploy/prison.py`, `solve.py` |

---

## 4. Bottom line

- **Best four verified candidates for a finite Rattle policy study:** **PyStorage**, **Flaglang**, **OnlyEcho**, **FlagROM**.
- **Best pure-logic/allowlist case:** **PyStorage** (explicit `secret_` prefix ACL + parser record injection; official solution line 59).
- **Best finite table/denylist case:** **Flaglang** (finite country/ISO table; official `solve.md`).
- **Best command/resource-selection case:** **OnlyEcho** (only `echo` allowed; official payload uses bash parsing differential), though parser semantics make Rattle modeling heavier.
- **Best resource-confined state machine:** **FlagROM** (4-bit bank mask + stale address validity; official payload), though hardware/Verilog abstraction is a drawback.
- **Reserve:** **rustshop** (clean serde allowlist bypass) but weak on self-contained Rattle fit, license, and commit-pinned organizer solution.
