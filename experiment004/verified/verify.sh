#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
export PATH="$root/bin:$root/bin/cbmc-local/usr/bin:$PATH"
cd "$here"
python3 check-boundary.py
cbmc harness.c --unwind 2 --unwinding-assertions > cbmc.log 2>&1
tail -3 cbmc.log
cd "$root/rattle"
mkdir -p todo/{src,proofs,verified/src,verified/proofs}
cp "$here"/../BUILD.bazel todo/
cp "$here"/../src/lib.rt todo/src/
cp "$here"/../proofs/Lib.antt todo/proofs/
cp "$here"/{BUILD.bazel,adapter.c} todo/verified/
cp "$here"/src/main.rt todo/verified/src/
cp "$here"/proofs/Lib.antt todo/verified/proofs/
bazel build --jobs=4 //todo/verified:secure > "$here/rattle.log" 2>&1
install -m755 bazel-bin/todo/verified/secure "$here/todos"
install -m644 bazel-bin/todo/verified/secure.verdict.axioms "$here/axioms.txt"
cd "$here"
bash test.sh
sha256sum todos
