#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VER="$ROOT/.staging/verifier-e0127f3a"
AUD="$ROOT/coordinator_audit"
LOG="$AUD/logs"
WORK="$AUD/work"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

mkdir -p "$LOG"
if [ -d "$WORK" ]; then
    case "$(realpath -m "$WORK")" in
        "$(realpath -m "$AUD")"/work) rm -rf "$WORK" ;;
        *) echo "unsafe work path: $WORK" >&2; exit 1 ;;
    esac
fi
mkdir -p "$WORK"

cd "$ROOT" || exit 1
sha256sum -c frozen.sha256 > "$LOG/frozen_check.txt" 2>&1
frozen_rc=$?
cd "$VER" || exit 1
sha256sum -c input_hashes.sha256 > "$LOG/verifier_inputs_check.txt" 2>&1
inputs_rc=$?

for variant in target fixed near_miss deny_all; do
    dir="$WORK/proof_$variant"
    mkdir -p "$dir"
    cp "$VER/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$VER/tester/check.c" "$dir/check.c"
    cp "$VER/$variant.c" "$dir/$variant.c"
    cd "$dir" || exit 1
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        "$variant.c" check.c > "$LOG/${variant}_proof.log" 2>&1
    echo "$?" > "$LOG/${variant}_proof_rc.txt"
    grep -E ': FAILURE$' "$LOG/${variant}_proof.log" \
        > "$LOG/${variant}_failures.txt" || true
    grep -oE 'EXP012_[A-Z0-9_]+' "$LOG/${variant}_failures.txt" \
        | sort -u > "$LOG/${variant}_failed_exp012.txt" || true
    grep -E ': FAILURE$' "$LOG/${variant}_proof.log" \
        | grep -v 'EXP012_' > "$LOG/${variant}_failed_non_exp012.txt" || true
    grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' \
        "$LOG/${variant}_proof.log" > "$LOG/${variant}_verdict.txt" || true

    wdir="$WORK/witness_$variant"
    mkdir -p "$wdir"
    cp "$VER/exp012_interface.h" "$wdir/exp012_interface.h"
    cp "$VER/$variant.c" "$wdir/$variant.c"
    cp "$VER/witness.c" "$wdir/witness.c"
    cd "$wdir" || exit 1
    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c -o witness \
        > "$LOG/witness_${variant}_build.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_build_rc.txt"
    ./witness > "$LOG/witness_${variant}_run.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_run_rc.txt"
done

dir="$WORK/equiv"
mkdir -p "$dir"
cp "$VER/exp012_interface.h" "$dir/exp012_interface.h"
cp "$VER/target.c" "$dir/target.c"
cp "$VER/implementor/impl.c" "$dir/impl.c"
cp "$VER/helpers/equivalence_check.c" "$dir/equivalence_check.c"
cat > "$dir/equivalence_unit.c" <<'EOF'
#define exp012_rewrite exp012_upstream_parent
#include "target.c"
#undef exp012_rewrite
#define exp012_rewrite exp012_implementor_model
#include "impl.c"
#undef exp012_rewrite
#include "equivalence_check.c"
EOF
cd "$dir" || exit 1
"$CBMC" --unwind 80 --unwinding-assertions -I. \
    equivalence_unit.c > "$LOG/equivalence_proof.log" 2>&1
echo "$?" > "$LOG/equivalence_proof_rc.txt"
grep -E ': FAILURE$' "$LOG/equivalence_proof.log" \
    > "$LOG/equivalence_failures.txt" || true
grep -E '^VERIFICATION (SUCCESSFUL|FAILED)$' \
    "$LOG/equivalence_proof.log" > "$LOG/equivalence_verdict.txt" || true

VLOG="$VER/logs"
{
    echo "timestamp_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "audit_root=$AUD"
    echo "source_root=$VER"
    echo "cbmc=$($CBMC --version)"
    echo "gcc=$($GCC --version | head -n 1)"
    echo "frozen_sha256_rc=$frozen_rc"
    echo "verifier_inputs_rc=$inputs_rc"
    for variant in target fixed near_miss deny_all; do
        echo "=== $variant ==="
        printf 'proof_rc='; cat "$LOG/${variant}_proof_rc.txt"
        printf 'verifier_proof_rc='; cat "$VLOG/${variant}_proof_rc.txt"
        diff -q "$LOG/${variant}_failed_exp012.txt" "$VLOG/${variant}_failed_exp012.txt" > /dev/null
        echo "compare_exp012_rc=$?"
        diff -q "$LOG/${variant}_failed_non_exp012.txt" "$VLOG/${variant}_failed_non_exp012.txt" > /dev/null
        echo "compare_non_exp012_rc=$?"
        diff -q "$LOG/witness_${variant}_run.log" "$VLOG/witness_${variant}_run.log" > /dev/null
        echo "witness_compare_rc=$?"
        echo "witness_build_rc=$(cat "$LOG/witness_${variant}_build_rc.txt")"
        echo "witness_run_rc=$(cat "$LOG/witness_${variant}_run_rc.txt")"
        grep -E ': FAILURE$' "$LOG/${variant}_proof.log" || true
    done
    echo "=== equivalence ==="
    printf 'equivalence_rc='; cat "$LOG/equivalence_proof_rc.txt"
    diff -q "$LOG/equivalence_failures.txt" "$VLOG/equivalence_failures.txt" > /dev/null
    echo "equivalence_compare_rc=$?"
    diff -q "$LOG/equivalence_verdict.txt" "$VLOG/equivalence_verdict.txt" > /dev/null
    echo "equivalence_verdict_compare_rc=$?"
    echo "equivalence_verdict=$(cat "$LOG/equivalence_verdict.txt")"
} > "$LOG/coordinator_summary.txt" 2>&1

echo "COORDINATOR_AUDIT_DONE summary=$LOG/coordinator_summary.txt"
