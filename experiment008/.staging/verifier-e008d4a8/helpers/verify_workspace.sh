#!/usr/bin/env bash
set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
if [ -f "$script_dir/../target/impl.rt" ]; then
    here=$(cd "$script_dir/.." && pwd)
    helper_dir="$script_dir"
else
    echo "cannot locate verifier workspace from $script_dir" >&2
    exit 2
fi

root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
export PATH="$root/bin:$PATH"
pkg="$root/rattle/exp008"
logs="$here/logs"
mkdir -p "$logs"

{
    echo "date_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "host=$(uname -a)"
    echo "rattle_root=$root"
    echo "rattle_commit=$(git -C "$root/rattle" rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "bazel=$(bazel --version 2>&1 | head -1)"
    echo "workspace=$here"
} > "$logs/environment.txt" 2>&1

sha256sum \
    "$here/exp008_interface.md" \
    "$here/reuse_schema.md" \
    "$here/target/impl.rt" \
    "$here/tester/check.rt" \
    "$here/safe_control/impl.rt" \
    "$here/safe_control/near_miss.rt" \
    "$here/proofs_Lib.antt" \
    "$here/specs_Lib.antt" \
    "$here/BUILD.bazel.template" \
    "$here/implementation_notes.md" \
    "$here/reuse_notes.md" \
    > "$logs/input_hashes.sha256" 2>&1

{
    echo "macro_references:"
    grep -oE 'record_impl::[A-Za-z0-9_!]+' "$here/tester/check.rt" | sort -u || true
    echo "assertion_names:"
    grep -oE 'EXP008_[A-Za-z0-9_]+' "$here/tester/check.rt" | sort -u || true
    echo "verification_functions:"
    grep -E '^pub fn ' "$here/tester/check.rt" || true
    echo "forbidden_loop_or_helper_scan:"
    grep -n -E 'while |for |loop |fn [A-Za-z0-9_]+\(' "$here/tester/check.rt" || true
} > "$logs/symbol_audit.txt" 2>&1

rm -rf "$pkg"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs"
cp "$here/BUILD.bazel.template" "$pkg/BUILD.bazel"
cp "$here/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$here/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$here/tester/check.rt" "$pkg/src/check.rt"

summary="$logs/summary.txt"
: > "$summary"

build_witness() {
    local label="$1"
    local driver="$2"
    cp "$driver" "$pkg/src/witness.rt"
    find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
    cd "$root/rattle"
    bazel build --jobs=4 //exp008:witness \
        > "$logs/witness_${label}_build.log" 2>&1
    local rc_build=$?
    local rc_run=255
    if [ "$rc_build" -eq 0 ]; then
        bazel-bin/exp008/witness > "$logs/witness_${label}_run.log" 2>&1
        rc_run=$?
    fi
    echo "witness_${label}_build_rc=$rc_build" >> "$summary"
    echo "witness_${label}_run_rc=$rc_run" >> "$summary"
}

cd "$root/rattle"

cp "$here/target/impl.rt" "$pkg/src/impl.rt"
find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +

bazel build --jobs=4 --output_groups=code //exp008:record_impl //exp008:check \
    > "$logs/typecheck_target.log" 2>&1
rc_type_target=$?

bazel build --jobs=4 //exp008:check \
    > "$logs/target_proof.log" 2>&1
rc_target_proof=$?
grep -E '^    goal ' "$logs/target_proof.log" > "$logs/target_failed_goals.txt" || true
grep -oE 'goal assert!abort-else-EXP008_[A-Za-z0-9_]*-allowed' \
    "$logs/target_proof.log" | sort -u > "$logs/target_named_goals.txt" || true
build_witness target "$helper_dir/witness_target.rt"

cp "$here/safe_control/impl.rt" "$pkg/src/impl.rt"
find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +
bazel build --jobs=4 --output_groups=code //exp008:record_impl //exp008:check \
    > "$logs/typecheck_safe.log" 2>&1
rc_type_safe=$?
bazel build --jobs=4 //exp008:check \
    > "$logs/safe_proof.log" 2>&1
rc_safe_proof=$?
build_witness safe "$helper_dir/witness_safe.rt"

cp "$here/safe_control/near_miss.rt" "$pkg/src/impl.rt"
find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +
bazel build --jobs=4 --output_groups=code //exp008:record_impl //exp008:check \
    > "$logs/typecheck_near_miss.log" 2>&1
rc_type_near=$?
bazel build --jobs=4 //exp008:check \
    > "$logs/near_miss_proof.log" 2>&1
rc_near_proof=$?
build_witness near_miss "$helper_dir/witness_near_miss.rt"

{
    echo "typecheck_target_rc=$rc_type_target"
    echo "target_proof_rc=$rc_target_proof"
    echo "target_named_goal_count=$(wc -l < "$logs/target_named_goals.txt")"
    echo "typecheck_safe_rc=$rc_type_safe"
    echo "safe_proof_rc=$rc_safe_proof"
    echo "typecheck_near_miss_rc=$rc_type_near"
    echo "near_miss_proof_rc=$rc_near_proof"
} >> "$summary"

cat "$summary"
echo "logs saved under $logs"
