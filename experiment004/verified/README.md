# SQL injection experiment · checked CLI

Run from experiment004/verified in PowerShell. This is a separate build from
the earlier planner-only version. The database lives in the current directory.

    wsl -d Ubuntu -- ./todos add "Buy milk"
    wsl -d Ubuntu -- ./todos list
    wsl -d Ubuntu -- bash verify.sh
    wsl -d Ubuntu -- bash controls.sh

Use the bootstrapped checkout described in ../README.md with Bazel 9.3.1,
CBMC 6.11.0 (PATH or $RATTLE_ROOT/bin/cbmc-local/usr/bin), Python 3 for the
cross-check and Ubuntu libsqlite3.so.0. verify.sh copies the sources into
the checkout under rattle/todo and builds //todo/verified:secure. controls.sh
uses a separate package under todo/verified/controls. No Python runs in the CLI.

## Claim and evidence

For any title, SQL text supplied by this application is confined to three
fixed statements. In particular, the only insert is

    INSERT INTO todos (title) VALUES (?)

The CLI selects operations. A title may affect acceptance and the bound
value. It cannot supply SQL syntax. This does not prohibit different SQL
for different commands, nor require an invalid command to execute anything.

1. Rattle checks main against preconditions specifying the complete SQL
   byte sequence at each foreign call, including the trailing zero for
   sqlite3_exec. The insert uses an explicit byte length instead.
   The planner also preserves the input bytes. See src/main.rt, ../src/lib.rt,
   rattle.log and axioms.txt. The three foreign functions are explicit axioms.
2. check-boundary.py compares those precondition bytes with the SQL arrays
   in harness.c. This is a consistency check, not a formal ABI proof.
3. CBMC checks adapter.c itself, included by harness.c. For a single call,
   operation, title length and modeled SQLite statuses are symbolic. The
   adapter forwards the expected SQL buffer. A successful prepare and bind
   of the original title pointer and length at index 1 must precede step.
   Title contents need no enumeration because the adapter never reads them.
   The caller keeps the bytes alive through finalize. Oversize lengths are
   rejected before use. No adapter loop is abstracted away. Unwinding
   assertions are enabled. See cbmc.log.
4. test.sh exercises real SQLite with isolated files. controls.sh requires
   a specific Rattle precondition failure for title-as-SQL and a CBMC assertion
   failure for slot 2. See bad-source.log and bad-slot.log.

## What is trusted

The reasoning combines two separate checks by inspection of the interface.
Rattle's verdict applies to MIR under foreign assumptions. CBMC models
SQLite calls, not SQLite internals. It treats SQL and title as separate
buffers, uses a single abstract connection and statement, and does not run
the output callback. That callback only prints the returned text. We assume
valid FFI layout, compiler and linker behavior, ordinary valid SQLite handles,
a trusted database schema and environment, and SQLite's documented parameter
semantics (https://www.sqlite.org/c3ref/bind_blob.html). The proof does not
cover malicious schema objects, library defects, arbitrary binary behavior,
terminal escaping, or general CLI functional correctness.
