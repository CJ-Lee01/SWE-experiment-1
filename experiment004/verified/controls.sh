#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
export PATH="$root/bin:$root/bin/cbmc-local/usr/bin:$PATH"
cd "$root/rattle"
# Separate negative-control package. The production source stays unchanged.
mkdir -p todo/verified/controls/{src,proofs}
cd todo/verified/controls
cp "$here"/{BUILD.bazel,adapter.c,harness.c} .
cp "$here"/proofs/Lib.antt proofs/
sed 's/todo_add(INSERT, binding)/todo_add(binding, binding)/' "$here/src/main.rt" > src/main.rt
if bazel build --jobs=4 //todo/verified/controls:secure > "$here/bad-source.log" 2>&1; then exit 1; fi
grep -m1 "goal todo_add-status-requires" "$here/bad-source.log"
sed -i 's/sqlite3_bind_text(stmt, 1,/sqlite3_bind_text(stmt, 2,/' adapter.c
if cbmc harness.c --unwind 2 --unwinding-assertions > "$here/bad-slot.log" 2>&1; then exit 1; fi
grep 'sqlite3_bind_text.assertion.2.*FAILURE' "$here/bad-slot.log"
