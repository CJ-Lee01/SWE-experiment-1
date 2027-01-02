#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$ROOT/logs/preflight"
WORK="$LOG/work"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

mkdir -p "$LOG"
if [ -d "$WORK" ]; then
    case "$(realpath -m "$WORK")" in
        "$(realpath -m "$ROOT")"/logs/preflight/work) rm -rf "$WORK" ;;
        *) echo "unsafe work path: $WORK" >&2; exit 1 ;;
    esac
fi
mkdir -p "$WORK"

for variant in target fixed near_miss deny_all; do
    dir="$WORK/$variant"
    mkdir -p "$dir"
    cp "$ROOT/public/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$ROOT/coordinator_source/preflight_check.c" "$dir/preflight_check.c"
    cp "$ROOT/coordinator_source/variants/$variant.c" "$dir/$variant.c"
    cp "$ROOT/coordinator_source/witness.c" "$dir/witness.c"
    cd "$dir" || exit 1
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        "$variant.c" preflight_check.c > "$LOG/${variant}_proof.log" 2>&1
    echo "$?" > "$LOG/${variant}_proof_rc.txt"
    grep -E ': FAILURE$' "$LOG/${variant}_proof.log" \
        > "$LOG/${variant}_failures.txt" || true
    grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' \
        "$LOG/${variant}_proof.log" > "$LOG/${variant}_verdict.txt" || true
    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c -o witness \
        > "$LOG/${variant}_witness_build.log" 2>&1
    echo "$?" > "$LOG/${variant}_witness_build_rc.txt"
    ./witness > "$LOG/${variant}_witness_run.log" 2>&1
    echo "$?" > "$LOG/${variant}_witness_run_rc.txt"
done

echo "PREFLIGHT_DONE log=$LOG"
