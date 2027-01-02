#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$ROOT/logs/precheck"
WORK="$LOG/work"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"
CHECK="$ROOT/.staging/tester-e0127f3a/check.c"
IMPL="$ROOT/.staging/impl-e0127f3a/impl.c"

mkdir -p "$LOG"
if [ -d "$WORK" ]; then
    case "$(realpath -m "$WORK")" in
        "$(realpath -m "$ROOT")"/logs/precheck/work) rm -rf "$WORK" ;;
        *) echo "unsafe work path: $WORK" >&2; exit 1 ;;
    esac
fi
mkdir -p "$WORK"

grep -nEi 'ebt_snat|ebtables|netfilter|skb_ensure|skb_store|skb_header|NAT_ARP_BIT|EBT_DROP|torvalds|CVE-|CWE-|Linux|vulnerab|exploit|upstream' \
    "$CHECK" > "$LOG/leak_scan.txt" 2>&1 || true

for variant in target fixed near_miss deny_all; do
    dir="$WORK/proof_$variant"
    mkdir -p "$dir"
    cp "$ROOT/public/exp012_interface.h" "$dir/exp012_interface.h"
    cp "$CHECK" "$dir/check.c"
    cp "$ROOT/coordinator_source/variants/$variant.c" "$dir/$variant.c"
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
    cp "$ROOT/public/exp012_interface.h" "$wdir/exp012_interface.h"
    cp "$ROOT/coordinator_source/variants/$variant.c" "$wdir/$variant.c"
    cp "$ROOT/coordinator_source/witness.c" "$wdir/witness.c"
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
cp "$ROOT/public/exp012_interface.h" "$dir/exp012_interface.h"
cp "$ROOT/coordinator_source/variants/target.c" "$dir/target.c"
cp "$IMPL" "$dir/impl.c"
cp "$ROOT/coordinator_source/equivalence_check.c" "$dir/equivalence_check.c"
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

{
    echo "leak_scan_hits=$(wc -l < "$LOG/leak_scan.txt")"
    for variant in target fixed near_miss deny_all; do
        printf '%s rc=' "$variant"; cat "$LOG/${variant}_proof_rc.txt"
        printf '%s failed=' "$variant"; tr '\n' ',' < "$LOG/${variant}_failed_exp012.txt"; echo
        printf '%s non_exp012=' "$variant"; wc -l < "$LOG/${variant}_failed_non_exp012.txt"
        printf '%s witness=' "$variant"; cat "$LOG/witness_${variant}_build_rc.txt" | tr -d '\n'; printf '/'; cat "$LOG/witness_${variant}_run_rc.txt"
    done
    printf 'equivalence_rc='; cat "$LOG/equivalence_proof_rc.txt"
    cat "$LOG/equivalence_verdict.txt"
} > "$LOG/summary.txt"

echo "PRECHECK_DONE summary=$LOG/summary.txt"
