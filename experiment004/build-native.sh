#!/usr/bin/env bash
set -euo pipefail
project=$(cd "$(dirname "$0")" && pwd)
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
cd "$root/rattle"
export PATH="$root/bin:$PATH"
mkdir -p todo/src
mkdir -p todo/proofs todo/cli/src
cp "$project"/proofs/Lib.antt todo/proofs/
cp "$project"/src/lib.rt todo/src/
cp "$project"/BUILD.bazel todo/
cp "$project"/cli/BUILD.bazel todo/cli/
cp "$project"/cli/src/main.rt todo/cli/src/
bazel build --jobs=4 //todo:todo > "$project"/planner.log 2>&1 || { tail -18 "$project"/planner.log; exit 1; }
bazel build --jobs=4 //todo/cli:todos > "$project"/cli.log 2>&1 || { tail -20 "$project"/cli.log; exit 1; }
install -m755 bazel-bin/todo/cli/todos "$project/todos"
bash "$project/test-native.sh"

