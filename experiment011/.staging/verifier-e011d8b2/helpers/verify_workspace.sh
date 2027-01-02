#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$ROOT/logs"
WORK="$LOG/work"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

rm -rf "$WORK"
mkdir -p "$LOG" "$WORK"

{
    echo "timestamp_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "workspace=$ROOT"
    echo "cbmc=$($CBMC --version)"
    echo "gcc=$($GCC --version | head -n 1)"
} > "$LOG/environment.txt"

cd "$ROOT" || exit 1
sha256sum -c input_hashes.sha256 > "$LOG/hash_before.txt" 2>&1
echo "hash_before_rc=$?" >> "$LOG/environment.txt"

if [ -f "$ROOT/tester/check.c" ]; then
    grep -nE 'labeled_response|UnrealIRCd|unrealircd|CVE-|CWE-|exploit' \
        "$ROOT/tester/check.c" > "$LOG/leak_scan.txt" 2>&1 || true
    grep -oE 'EXP011_[A-Z0-9_]+' "$ROOT/tester/check.c" \
        | sort -u > "$LOG/assertion_names.txt" || true
else
    echo "missing tester/check.c" > "$LOG/leak_scan.txt"
    : > "$LOG/assertion_names.txt"
fi

run_proof() {
    variant="$1"
    src="$2"
    dir="$WORK/proof_$variant"
    mkdir -p "$dir"
    cp "$ROOT/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$ROOT/tester/check.c" "$dir/check.c"
    cp "$ROOT/$src" "$dir/$src"
    cp "$ROOT/strpbrk_model.c" "$dir/strpbrk_model.c"
    cd "$dir" || return 1
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        "$src" check.c strpbrk_model.c \
        > "$LOG/${variant}_proof.log" 2>&1
    rc=$?
    echo "$rc" > "$LOG/${variant}_proof_rc.txt"
    grep -E '^\[[^]]+\].*: (SUCCESS|FAILURE)$' \
        "$LOG/${variant}_proof.log" > "$LOG/${variant}_all_properties.txt" || true
    grep -E ': FAILURE$' \
        "$LOG/${variant}_proof.log" > "$LOG/${variant}_failures.txt" || true
    grep -oE 'EXP011_[A-Z0-9_]+' \
        "$LOG/${variant}_failures.txt" | sort -u \
        > "$LOG/${variant}_failed_exp011.txt" || true
    grep -E ': FAILURE$' "$LOG/${variant}_proof.log" \
        | grep -v 'EXP011_' \
        > "$LOG/${variant}_failed_non_exp011.txt" || true
    grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' \
        "$LOG/${variant}_proof.log" > "$LOG/${variant}_verdict.txt" || true
    return 0
}

run_proof target target.c
run_proof fixed fixed.c
run_proof near_miss near_miss.c
run_proof deny_all deny_all.c

for variant in target fixed near_miss deny_all; do
    dir="$WORK/witness_$variant"
    mkdir -p "$dir"
    cp "$ROOT/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$ROOT/$variant.c" "$dir/$variant.c"
    cp "$ROOT/witness.c" "$dir/witness.c"
    cp "$ROOT/strpbrk_model.c" "$dir/strpbrk_model.c"
    cd "$dir" || exit 1
    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c strpbrk_model.c -o witness \
        > "$LOG/witness_${variant}_build.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_build_rc.txt"
    ./witness > "$LOG/witness_${variant}_run.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_run_rc.txt"
done

if [ -f "$ROOT/implementor/impl.c" ]; then
    dir="$WORK/equiv"
    mkdir -p "$dir"
    cp "$ROOT/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$ROOT/target.c" "$dir/target.c"
    cp "$ROOT/implementor/impl.c" "$dir/impl.c"
    cp "$ROOT/helpers/equivalence_check.c" "$dir/equivalence_check.c"
    cp "$ROOT/strpbrk_model.c" "$dir/strpbrk_model.c"
    cat > "$dir/equivalence_unit.c" <<'EOF'
#define exp011_accept_tag exp011_upstream_parent
#include "target.c"
#undef exp011_accept_tag
#define exp011_accept_tag exp011_implementor_model
#include "impl.c"
#undef exp011_accept_tag
#include "equivalence_check.c"
EOF
    cd "$dir" || exit 1
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        equivalence_unit.c strpbrk_model.c \
        > "$LOG/equivalence_proof.log" 2>&1
    echo "$?" > "$LOG/equivalence_proof_rc.txt"
    grep -E ': FAILURE$' "$LOG/equivalence_proof.log" \
        > "$LOG/equivalence_failures.txt" || true
    grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' \
        "$LOG/equivalence_proof.log" > "$LOG/equivalence_verdict.txt" || true
else
    echo "1" > "$LOG/equivalence_proof_rc.txt"
    echo "missing implementor/impl.c" > "$LOG/equivalence_failures.txt"
    echo "MISSING" > "$LOG/equivalence_verdict.txt"
fi

cd "$ROOT" || exit 1
sha256sum -c input_hashes.sha256 > "$LOG/hash_after.txt" 2>&1
echo "hash_after_rc=$?" >> "$LOG/environment.txt"

{
    echo "=== environment ==="
    cat "$LOG/environment.txt"
    echo "=== assertion names in check.c ==="
    cat "$LOG/assertion_names.txt"
    echo "=== leak scan hits (empty is good) ==="
    cat "$LOG/leak_scan.txt"
    for variant in target fixed near_miss deny_all; do
        echo "=== $variant ==="
        printf 'proof_rc='; cat "$LOG/${variant}_proof_rc.txt"
        printf 'verdict='; cat "$LOG/${variant}_verdict.txt"
        echo "failed EXP011:"
        cat "$LOG/${variant}_failed_exp011.txt"
        echo "failed non-EXP011:"
        cat "$LOG/${variant}_failed_non_exp011.txt"
        printf 'witness_build_rc='; cat "$LOG/witness_${variant}_build_rc.txt"
        printf 'witness_run_rc='; cat "$LOG/witness_${variant}_run_rc.txt"
    done
    echo "=== implementor equivalence ==="
    printf 'equivalence_rc='; cat "$LOG/equivalence_proof_rc.txt"
    cat "$LOG/equivalence_verdict.txt"
    cat "$LOG/equivalence_failures.txt"
} > "$LOG/summary.txt" 2>&1

echo "VERIFIER_HELPER_DONE summary=$LOG/summary.txt"
