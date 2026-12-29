#!/bin/bash
set -eu
cd "$(dirname "$0")"
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
tmp=$(mktemp -d)
trap 'rm -f "$tmp/Lib.antt" "$tmp/antt-project.json"; rmdir "$tmp"' EXIT
cp proof/Lib.antt "$tmp/"
printf '{"name":"todo","src":".","mounts":{"std":"%s/antt/lib"}}\n' "$root" > "$tmp/antt-project.json"
"$root/antt/target/release/antt" check "$tmp/Lib.antt"