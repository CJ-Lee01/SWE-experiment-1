#!/usr/bin/env bash
set -u
ROOT=/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment011
OUT="$ROOT/logs/implementor_validation"
WORK="$OUT/work"
CBMC="$HOME/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc"
rm -rf "$WORK"
mkdir -p "$WORK"
cp "$ROOT/public/exp011_interface.h" "$WORK/exp011_interface.h"
cp "$ROOT/coordinator_source/variants/target.c" "$WORK/target.c"
cp "$ROOT/coordinator_source/equivalence_check.c" "$WORK/equivalence_check.c"
cp "$ROOT/coordinator_source/strpbrk_model.c" "$WORK/strpbrk_model.c"
cp "$ROOT/.staging/impl-e011d8b2/impl.c" "$WORK/impl.c"
cat > "$WORK/equivalence_unit.c" <<'EOF'
#define exp011_accept_tag exp011_upstream_parent
#include "target.c"
#undef exp011_accept_tag
#define exp011_accept_tag exp011_implementor_model
#include "impl.c"
#undef exp011_accept_tag
#include "equivalence_check.c"
EOF
cd "$WORK"
"$CBMC" --unwind 80 --unwinding-assertions -I. equivalence_unit.c strpbrk_model.c \
    > "$OUT/equivalence_proof.log" 2>&1
rc=$?
echo "equivalence_rc=$rc"
grep -E '^\[[^]]+\].*: (SUCCESS|FAILURE)$|^VERIFICATION' "$OUT/equivalence_proof.log"
