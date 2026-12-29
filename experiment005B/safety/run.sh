#!/usr/bin/env bash
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
export PATH="$root/bin:$PATH"
pkg="$root/rattle/slot005b_safety"
mkdir -p "$pkg"
cp -r "$here/slot005b/." "$pkg/"
logs="$here/logs"
mkdir -p "$logs"
cd "$root/rattle"

for label in a b; do
    t0=$(date +%s.%N)
    bazel build --jobs=4 --output_groups=code "//slot005b_safety:$label" > "$logs/${label}_typecheck.log" 2>&1
    rc=$?
    t1=$(date +%s.%N)
    echo "$t1 - $t0" | bc > "$logs/${label}_typecheck.time"
    printf '%s %s typecheck rc=%s time=%ss\n' "$label" "$( [ $rc -eq 0 ] && echo PASS || echo FAIL )" "$rc" "$(cat "$logs/${label}_typecheck.time")"

    t0=$(date +%s.%N)
    bazel build --jobs=4 "//slot005b_safety:$label" > "$logs/${label}_verify.log" 2>&1
    rc=$?
    t1=$(date +%s.%N)
    echo "$t1 - $t0" | bc > "$logs/${label}_verify.time"
    printf '%s %s verify rc=%s time=%ss\n' "$label" "$( [ $rc -eq 0 ] && echo PASS || echo FAIL )" "$rc" "$(cat "$logs/${label}_verify.time")"
done
