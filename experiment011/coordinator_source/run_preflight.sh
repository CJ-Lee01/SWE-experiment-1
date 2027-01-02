#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$ROOT/logs/preflight/work"
OUT="$ROOT/logs/preflight"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

mkdir -p "$WORK"

echo "cbmc=$($CBMC --version)"
echo "gcc=$($GCC --version | head -n 1)"

for variant in target fixed near_miss deny_all; do
    dir="$WORK/$variant"
    mkdir -p "$dir"
    cp "$ROOT/public/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$ROOT/coordinator_source/variants/$variant.c" "$dir/$variant.c"
    cp "$ROOT/coordinator_source/preflight_check.c" "$dir/preflight_check.c"
    cp "$ROOT/coordinator_source/witness.c" "$dir/witness.c"
    cp "$ROOT/coordinator_source/strpbrk_model.c" "$dir/strpbrk_model.c"

    cd "$dir"
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        "$variant.c" preflight_check.c strpbrk_model.c \
        > "$OUT/${variant}_proof.log" 2>&1
    echo "proof $variant rc=$?"
    grep -E '^\[main\.assertion\.[0-9]+\].*: (SUCCESS|FAILURE)$' \
        "$OUT/${variant}_proof.log" || true
    grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' "$OUT/${variant}_proof.log" || true

    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c strpbrk_model.c -o "$dir/witness" \
        > "$OUT/${variant}_witness_build.log" 2>&1
    echo "witness_build $variant rc=$?"
    "$dir/witness" > "$OUT/${variant}_witness_run.log" 2>&1
    echo "witness_run $variant rc=$?"
done
