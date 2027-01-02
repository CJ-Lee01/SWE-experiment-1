#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$ROOT/logs"
WORK="$LOG/work"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

mkdir -p "$LOG"
if [ -d "$WORK" ]; then
    case "$(realpath -m "$WORK")" in
        "$(realpath -m "$ROOT")"/logs/work) rm -rf "$WORK" ;;
        *) echo "unsafe work path: $WORK" >&2; exit 1 ;;
    esac
fi
mkdir -p "$WORK"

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
    grep -nEi 'ebt_snat|ebtables|netfilter|skb_ensure|skb_store|skb_header|NAT_ARP_BIT|EBT_DROP|torvalds|CVE-|CWE-|Linux|vulnerab|exploit|upstream' \
        "$ROOT/tester/check.c" > "$LOG/leak_scan.txt" 2>&1 || true
    grep -oE '"EXP012_[A-Z0-9_]+"' "$ROOT/tester/check.c" \
        | tr -d '"' | sort -u > "$LOG/assertion_names.txt" || true
else
    echo "missing tester/check.c" > "$LOG/leak_scan.txt"
    : > "$LOG/assertion_names.txt"
fi

run_proof() {
    variant="$1"
    dir="$WORK/proof_$variant"
    mkdir -p "$dir"
    cp "$ROOT/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$ROOT/tester/check.c" "$dir/check.c"
    cp "$ROOT/$variant.c" "$dir/$variant.c"
    cd "$dir" || return 1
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
    return 0
}

run_proof target
run_proof fixed
run_proof near_miss
run_proof deny_all

for variant in target fixed near_miss deny_all; do
    dir="$WORK/witness_$variant"
    mkdir -p "$dir"
    cp "$ROOT/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$ROOT/$variant.c" "$dir/$variant.c"
    cp "$ROOT/witness.c" "$dir/witness.c"
    cd "$dir" || exit 1
    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c -o witness \
        > "$LOG/witness_${variant}_build.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_build_rc.txt"
    ./witness > "$LOG/witness_${variant}_run.log" 2>&1
    echo "$?" > "$LOG/witness_${variant}_run_rc.txt"
done

if [ -f "$ROOT/implementor/impl.c" ]; then
    dir="$WORK/equiv"
    mkdir -p "$dir"
    cp "$ROOT/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$ROOT/target.c" "$dir/target.c"
    cp "$ROOT/implementor/impl.c" "$dir/impl.c"
    cp "$ROOT/helpers/equivalence_check.c" "$dir/equivalence_check.c"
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
        echo "failed EXP012:"
        cat "$LOG/${variant}_failed_exp012.txt"
        echo "failed non-EXP012:"
        cat "$LOG/${variant}_failed_non_exp012.txt"
        printf 'witness_build_rc='; cat "$LOG/witness_${variant}_build_rc.txt"
        printf 'witness_run_rc='; cat "$LOG/witness_${variant}_run_rc.txt"
    done
    echo "=== implementor equivalence ==="
    printf 'equivalence_rc='; cat "$LOG/equivalence_proof_rc.txt"
    cat "$LOG/equivalence_verdict.txt"
    cat "$LOG/equivalence_failures.txt"
} > "$LOG/summary.txt" 2>&1

echo "VERIFIER_HELPER_DONE summary=$LOG/summary.txt"
