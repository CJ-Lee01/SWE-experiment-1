#!/usr/bin/env bash
set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
if [ -f "$script_dir/target/impl.rt" ]; then
    here="$script_dir"
    helper_dir="$script_dir/helpers"
elif [ -f "$script_dir/../target/impl.rt" ]; then
    here=$(cd "$script_dir/.." && pwd)
    helper_dir="$script_dir"
else
    echo "cannot locate verifier workspace from $script_dir" >&2
    exit 2
fi
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
export PATH="$root/bin:$PATH"
pkg="$root/rattle/exp007r2"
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
    "$here/exp007_rattle_interface.md" \
    "$here/target/impl.rt" \
    "$here/tester/check.rt" \
    "$here/safe_control/impl.rt" \
    "$here/proofs_Lib.antt" \
    "$here/specs_Lib.antt" \
    "$here/BUILD.bazel.template" \
    > "$logs/input_hashes.sha256" 2>&1

rm -rf "$root/rattle/exp007r2"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs"
cp "$here/BUILD.bazel.template" "$pkg/BUILD.bazel"
cp "$here/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$here/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$here/tester/check.rt" "$pkg/src/check.rt"

summary="$logs/summary.txt"
: > "$summary"

cd "$root/rattle"

cp "$here/target/impl.rt" "$pkg/src/impl.rt"
find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +

bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check \
    > "$logs/typecheck_target.log" 2>&1
rc_type_target=$?

bazel build --jobs=4 //exp007r2:check \
    > "$logs/target_proof.log" 2>&1
rc_target_proof=$?
grep -E '^    goal ' "$logs/target_proof.log" > "$logs/target_failed_goals.txt" || true
grep -oE 'goal assert!abort-else-EXP007_[A-Za-z0-9_]*-allowed' \
    "$logs/target_proof.log" | sort -u > "$logs/target_named_goals.txt" || true

cp "$helper_dir/witness_target.rt" "$pkg/src/witness.rt"
find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
bazel build --jobs=4 //exp007r2:witness \
    > "$logs/witness_target_build.log" 2>&1
rc_witness_target_build=$?
if [ "$rc_witness_target_build" -eq 0 ]; then
    bazel-bin/exp007r2/witness > "$logs/witness_target_run.log" 2>&1
    rc_witness_target_run=$?
else
    rc_witness_target_run=255
fi

cp "$here/safe_control/impl.rt" "$pkg/src/impl.rt"
find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +

bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check \
    > "$logs/typecheck_safe.log" 2>&1
rc_type_safe=$?

bazel build --jobs=4 //exp007r2:check \
    > "$logs/safe_proof.log" 2>&1
rc_safe_proof=$?

cp "$helper_dir/witness_safe.rt" "$pkg/src/witness.rt"
find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
bazel build --jobs=4 //exp007r2:witness \
    > "$logs/witness_safe_build.log" 2>&1
rc_witness_safe_build=$?
if [ "$rc_witness_safe_build" -eq 0 ]; then
    bazel-bin/exp007r2/witness > "$logs/witness_safe_run.log" 2>&1
    rc_witness_safe_run=$?
else
    rc_witness_safe_run=255
fi

{
    echo "typecheck_target_rc=$rc_type_target"
    echo "target_proof_rc=$rc_target_proof"
    echo "target_named_goal_count=$(wc -l < "$logs/target_named_goals.txt")"
    echo "witness_target_build_rc=$rc_witness_target_build"
    echo "witness_target_run_rc=$rc_witness_target_run"
    echo "typecheck_safe_rc=$rc_type_safe"
    echo "safe_proof_rc=$rc_safe_proof"
    echo "witness_safe_build_rc=$rc_witness_safe_build"
    echo "witness_safe_run_rc=$rc_witness_safe_run"
} | tee -a "$summary"

echo "logs saved under $logs"
