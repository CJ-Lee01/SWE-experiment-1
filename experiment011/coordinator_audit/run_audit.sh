#!/usr/bin/env bash
set -u

EXP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AUDIT="$EXP_ROOT/coordinator_audit"
SRC="$EXP_ROOT/.staging/verifier-e011d8b2"
VER_LOGS="$SRC/logs"
WORK="$AUDIT/work"
LOGS="$AUDIT/logs"
CBMC="${CBMC:-$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc}"
GCC="${GCC:-gcc}"

rm -rf "$WORK"
mkdir -p "$WORK" "$LOGS"

{
    echo "timestamp_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "audit_root=$AUDIT"
    echo "source_root=$SRC"
    echo "cbmc=$($CBMC --version)"
    echo "gcc=$($GCC --version | head -n 1)"
} > "$LOGS/environment.txt"

cd "$EXP_ROOT" || exit 1
sha256sum -c frozen.sha256 > "$LOGS/frozen_sha256_check.txt" 2>&1
echo "frozen_sha256_rc=$?" >> "$LOGS/environment.txt"

cd "$SRC" || exit 1
sha256sum -c input_hashes.sha256 > "$LOGS/verifier_inputs_check.txt" 2>&1
echo "verifier_inputs_rc=$?" >> "$LOGS/environment.txt"

for variant in target fixed near_miss deny_all; do
    dir="$WORK/proof_$variant"
    mkdir -p "$dir"
    cp "$SRC/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$SRC/$variant.c" "$dir/$variant.c"
    cp "$SRC/strpbrk_model.c" "$dir/strpbrk_model.c"
    cp "$SRC/tester/check.c" "$dir/check.c"
    cd "$dir" || exit 1
    "$CBMC" --unwind 80 --unwinding-assertions -I. \
        "$variant.c" check.c strpbrk_model.c \
        > "$LOGS/${variant}_proof.log" 2>&1
    echo "$?" > "$LOGS/${variant}_proof_rc.txt"
    grep -E ': FAILURE$' "$LOGS/${variant}_proof.log" \
        > "$LOGS/${variant}_failures.txt" || true
    grep -oE 'EXP011_[A-Z0-9_]+' "$LOGS/${variant}_failures.txt" \
        | sort -u > "$LOGS/${variant}_failed_exp011.txt" || true
    grep -E ': FAILURE$' "$LOGS/${variant}_proof.log" \
        | grep -v 'EXP011_' \
        > "$LOGS/${variant}_failed_non_exp011.txt" || true
    diff -u "$VER_LOGS/${variant}_failed_exp011.txt" \
        "$LOGS/${variant}_failed_exp011.txt" \
        > "$LOGS/${variant}_compare_exp011.diff" 2>&1
    echo "$?" > "$LOGS/${variant}_compare_exp011_rc.txt"
    diff -u "$VER_LOGS/${variant}_failed_non_exp011.txt" \
        "$LOGS/${variant}_failed_non_exp011.txt" \
        > "$LOGS/${variant}_compare_non_exp011.diff" 2>&1
    echo "$?" > "$LOGS/${variant}_compare_non_exp011_rc.txt"
done

for variant in target fixed near_miss deny_all; do
    dir="$WORK/witness_$variant"
    mkdir -p "$dir"
    cp "$SRC/exp011_interface.h" "$dir/exp011_interface.h"
    cp "$SRC/$variant.c" "$dir/$variant.c"
    cp "$SRC/witness.c" "$dir/witness.c"
    cp "$SRC/strpbrk_model.c" "$dir/strpbrk_model.c"
    cd "$dir" || exit 1
    "$GCC" -std=c11 -Wall -Wextra -pedantic -I. \
        "$variant.c" witness.c strpbrk_model.c -o witness \
        > "$LOGS/witness_${variant}_build.log" 2>&1
    echo "$?" > "$LOGS/witness_${variant}_build_rc.txt"
    ./witness > "$LOGS/witness_${variant}_run.log" 2>&1
    echo "$?" > "$LOGS/witness_${variant}_run_rc.txt"
    diff -u "$VER_LOGS/witness_${variant}_run.log" \
        "$LOGS/witness_${variant}_run.log" \
        > "$LOGS/witness_${variant}_compare_run.diff" 2>&1
    echo "$?" > "$LOGS/witness_${variant}_compare_run_rc.txt"
done

dir="$WORK/equiv"
mkdir -p "$dir"
cp "$SRC/exp011_interface.h" "$dir/exp011_interface.h"
cp "$SRC/target.c" "$dir/target.c"
cp "$SRC/implementor/impl.c" "$dir/impl.c"
cp "$SRC/helpers/equivalence_check.c" "$dir/equivalence_check.c"
cp "$SRC/strpbrk_model.c" "$dir/strpbrk_model.c"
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
"$CBMC" --unwind 80 --unwinding-assertions -I. equivalence_unit.c strpbrk_model.c \
    > "$LOGS/equivalence_proof.log" 2>&1
echo "$?" > "$LOGS/equivalence_proof_rc.txt"
grep -E ': FAILURE$' "$LOGS/equivalence_proof.log" \
    > "$LOGS/equivalence_failures.txt" || true
diff -u "$VER_LOGS/equivalence_failures.txt" \
    "$LOGS/equivalence_failures.txt" \
    > "$LOGS/equivalence_compare.diff" 2>&1
echo "$?" > "$LOGS/equivalence_compare_rc.txt"

{
    cat "$LOGS/environment.txt"
    echo "=== failed EXP011 comparison (diff rc 0 = identical to verifier) ==="
    for variant in target fixed near_miss deny_all; do
        printf '%s: proof_rc=' "$variant"; cat "$LOGS/${variant}_proof_rc.txt"
        printf '  compare_exp011_rc='; cat "$LOGS/${variant}_compare_exp011_rc.txt"
        printf '  compare_non_exp011_rc='; cat "$LOGS/${variant}_compare_non_exp011_rc.txt"
        printf '  witness_build_rc='; cat "$LOGS/witness_${variant}_build_rc.txt"
        printf '  witness_run_rc='; cat "$LOGS/witness_${variant}_run_rc.txt"
        printf '  witness_compare_rc='; cat "$LOGS/witness_${variant}_compare_run_rc.txt"
        echo "  failed EXP011:"
        sed 's/^/    /' "$LOGS/${variant}_failed_exp011.txt"
        echo "  failed non-EXP011:"
        sed 's/^/    /' "$LOGS/${variant}_failed_non_exp011.txt"
    done
    printf 'equivalence_rc='; cat "$LOGS/equivalence_proof_rc.txt"
    printf 'equivalence_compare_rc='; cat "$LOGS/equivalence_compare_rc.txt"
} > "$LOGS/coordinator_summary.txt" 2>&1

echo "COORDINATOR_AUDIT_DONE summary=$LOGS/coordinator_summary.txt"
