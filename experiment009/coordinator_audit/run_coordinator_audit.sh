#!/usr/bin/env bash
set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
exp_dir=$(cd "$script_dir/.." && pwd)
root=${RATTLE_ROOT:-$HOME/rattle-todo-004}
pkg="$root/rattle/exp009audit"
export PATH="$root/bin:$PATH"

inputs=(
    ".staging/impl-e009d4b2/impl.rt"
    ".staging/tester-e009d4b2/check.rt"
    "safe_control/impl.rt"
    "safe_control/near_miss.rt"
    "safe_control/deny_all.rt"
    "public/proofs_Lib.antt"
    "public/specs_Lib.antt"
    "public/BUILD.bazel.template"
    "verifier_helpers/witness_target.rt"
    "verifier_helpers/witness_safe.rt"
    "verifier_helpers/witness_near_miss.rt"
    "verifier_helpers/witness_deny_all.rt"
)

cd "$exp_dir" || exit 2
sha256sum "${inputs[@]}" > "$script_dir/audit_input_hashes.sha256"

{
    echo "date_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "host=$(uname -a)"
    echo "rattle_root=$root"
    echo "rattle_commit=$(git -C "$root/rattle" rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "bazel=$(bazel --version 2>&1 | head -1)"
    echo "package=$pkg"
    echo "experiment_dir=$exp_dir"
} > "$script_dir/audit_environment.txt" 2>&1

if [ "$pkg" != "$root/rattle/exp009audit" ]; then
    echo "unexpected audit package path: $pkg" >&2
    exit 2
fi
rm -rf "$pkg"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs"
cp "$exp_dir/public/BUILD.bazel.template" "$pkg/BUILD.bazel"
cp "$exp_dir/public/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$exp_dir/public/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$exp_dir/.staging/tester-e009d4b2/check.rt" "$pkg/src/check.rt"

cd "$root/rattle" || exit 2

summary="$script_dir/summary.txt"
: > "$summary"

run_impl_case() {
    local name="$1"
    local impl_file="$2"
    local witness_file="$3"

    cp "$impl_file" "$pkg/src/impl.rt"
    find "$pkg" -type f \( -name '*.rt' -o -name '*.antt' \) -exec sed -i 's/\r$//' {} +

    bazel build --jobs=4 --output_groups=code \
        //exp009audit:catalog_impl //exp009audit:check \
        > "$script_dir/typecheck_${name}.log" 2>&1
    local rc_type=$?

    bazel build --jobs=4 //exp009audit:check \
        > "$script_dir/${name}_proof.log" 2>&1
    local rc_proof=$?

    grep -E '^    goal ' "$script_dir/${name}_proof.log" \
        > "$script_dir/${name}_failed_goals.txt" || true
    grep -oE 'goal assert!abort-else-EXP009_[A-Za-z0-9_]*-allowed' \
        "$script_dir/${name}_proof.log" | sort -u \
        > "$script_dir/${name}_named_goals.txt" || true

    cp "$witness_file" "$pkg/src/witness.rt"
    find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +

    bazel build --jobs=4 //exp009audit:witness \
        > "$script_dir/witness_${name}_build.log" 2>&1
    local rc_wbuild=$?

    local rc_wrun=255
    if [ "$rc_wbuild" -eq 0 ]; then
        bazel-bin/exp009audit/witness \
            > "$script_dir/witness_${name}_run.log" 2>&1
        rc_wrun=$?
    fi

    echo "typecheck_${name}_rc=$rc_type" >> "$summary"
    echo "${name}_proof_rc=$rc_proof" >> "$summary"
    echo "${name}_named_goal_count=$(wc -l < "$script_dir/${name}_named_goals.txt")" >> "$summary"
    echo "witness_${name}_build_rc=$rc_wbuild" >> "$summary"
    echo "witness_${name}_run_rc=$rc_wrun" >> "$summary"
}

run_impl_case target "$exp_dir/.staging/impl-e009d4b2/impl.rt" "$exp_dir/verifier_helpers/witness_target.rt"
run_impl_case safe "$exp_dir/safe_control/impl.rt" "$exp_dir/verifier_helpers/witness_safe.rt"
run_impl_case near_miss "$exp_dir/safe_control/near_miss.rt" "$exp_dir/verifier_helpers/witness_near_miss.rt"
run_impl_case deny_all "$exp_dir/safe_control/deny_all.rt" "$exp_dir/verifier_helpers/witness_deny_all.rt"

{
    echo "=== target proof goal and error scan ==="
    echo "goal_lines=$(grep -cE '^    goal ' "$script_dir/target_proof.log" || true)"
    echo "named_exp009_goals=$(wc -l < "$script_dir/target_named_goals.txt")"
    echo "non_exp009_goal_lines:"
    grep -E '^    goal ' "$script_dir/target_proof.log" | grep -v 'EXP009_' || true
    echo "implementation_side_error_keywords:"
    grep -nE 'bounds|overflow|panic|cast|loop' "$script_dir/target_proof.log" | grep -v 'EXP009_' | head -20 || true
    echo "=== control failed goal lines ==="
    echo "safe_goal_lines=$(grep -cE '^    goal ' "$script_dir/safe_proof.log" || true)"
    echo "near_miss_goal_lines=$(grep -cE '^    goal ' "$script_dir/near_miss_proof.log" || true)"
    echo "deny_all_goal_lines=$(grep -cE '^    goal ' "$script_dir/deny_all_proof.log" || true)"
    echo "=== named failed goals: coordinator ==="
    echo "target:"
    cat "$script_dir/target_named_goals.txt"
    echo "deny_all:"
    cat "$script_dir/deny_all_named_goals.txt"
} > "$script_dir/audit_goal_scan.txt" 2>&1

verifier_logs="$exp_dir/.staging/verifier-e009d4b2/logs"
{
    echo "=== named failed goals: verifier vs coordinator ==="
    echo "--- target ---"
    if diff -u "$verifier_logs/target_named_goals.txt" "$script_dir/target_named_goals.txt"; then
        echo "IDENTICAL"
    fi
    echo "--- deny_all ---"
    if diff -u "$verifier_logs/deny_all_named_goals.txt" "$script_dir/deny_all_named_goals.txt"; then
        echo "IDENTICAL"
    fi
    echo "=== exit code comparison ==="
    echo "verifier summary:"
    cat "$verifier_logs/summary.txt"
    echo "coordinator summary:"
    cat "$script_dir/summary.txt"
    echo "=== summary diff ==="
    if diff -u "$verifier_logs/summary.txt" "$script_dir/summary.txt"; then
        echo "IDENTICAL"
    fi
} > "$script_dir/comparison_with_verifier.txt" 2>&1

cat "$summary"
