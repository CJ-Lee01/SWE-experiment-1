#!/usr/bin/env bash
set -euo pipefail
run=$PWD
echo $$ > "$run/linux.pid"
exec >>"$run/build.log" 2>&1
trap 'rc=$?; echo "$rc $(date -Is)" > "$run/exit.txt"' EXIT
export PATH="$HOME/.cargo/bin:/usr/local/bin:/usr/bin:/bin"
export JOBS=4 CARGO_BUILD_JOBS=4 RAYON_NUM_THREADS=4
cd ~/rattle-todo-004/rattle
git rev-parse HEAD
date -Is
free -h
test ! -e build/stage1
(cd ../antt && rustup target add x86_64-unknown-linux-musl)
./bootstrap.sh | while IFS= read -r line; do
  echo "$line"
  if [[ "$line" =~ ^Stage\ ([0-5])$ ]]; then
    stage=${BASH_REMATCH[1]}
    echo "$(date -Is) started $stage" >> "$run/stages.log"
  fi
done
test -x build/rattle
cmp build/stage4/rattle build/stage5/rattle
sha256sum build/rattle > "$run/compiler.sha256"
echo "$(date -Is) bootstrap complete" >> "$run/stages.log"