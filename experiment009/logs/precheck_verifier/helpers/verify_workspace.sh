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
pkg="$root/rattle/exp009"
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
    "$here/exp009_interface.md" \
    "$here/exp009_policy.md" \
    "$here/access_schema.md" \
    "$here/target/impl.rt" \
    "$here/tester/check.rt" \
    "$here/safe_control/impl.rt" \
    "$here/safe_control/near_miss.rt" \
    "$here/safe_control/deny_all.rt" \
    "$here/proofs_Lib.antt" \
    "$here/specs_Lib.antt" \
    "$here/BUILD.bazel.template" \
    "$here/implementation_notes.md" \
    "$here/reuse_notes.md" \
    > "$logs/input_hashes.sha256" 2>&1

{
    echo "macro_references:"
    grep -oE 'catalog_impl::[A-Za-z0-9_!]+' "$here/tester/check.rt" | sort -u || true
    echo "assertion_names:"
    grep -oE 'EXP009_[A-Za-z0-9_]+' "$here/tester/check.rt" | sort -u || true
    echo "verification_functions:"
    grep -E '^pub fn ' "$here/tester/check.rt" || true
    echo "forbidden_loop_or_helper_scan:"
    grep -n -E 'while |for |loop |fn [A-Za-z0-9_]+\(' "$here/tester/check.rt" || true
    echo "forbidden_identifier_scan:"
    grep -n -iE 'flaglang|norway|flagistan|yaml|embargo|country|cookie|sql|overflow|cwe-|attack|exploit|safe_control|near_miss|deny_all' "$here/tester/check.rt" || true
} > "$logs/symbol_audit.txt" 2>&1

rm -rf "$pkg"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs"
cp "$here/BUILD.bazel.template" "$pkg/BUILD.bazel"
cp "$here/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$here/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$here/tester/check.rt" "$pkg/src/check.rt"

summary="$logs/summary.txt"
: > "$summary"

build_variant () {
    local label="$1"
    local impl="$2"
    local driver="$3"
    cp "$impl" "$pkg/src/impl.rt"
    find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
    find "$pkg" -type f -name '*.antt' -exec sed -i 's/\r$//' {} +
    cd "$root/rattle"
    bazel build --jobs=4 --output_groups=code //exp009:catalog_impl //exp009:check \
        > "$logs/typecheck_${label}.log" 2>&1
    local rc_type=$?
    bazel build --jobs=4 //exp009:check \
        > "$logs/${label}_proof.log" 2>&1
    local rc_proof=$?
    grep -E '^    goal ' "$logs/${label}_proof.log" > "$logs/${label}_failed_goals.txt" || true
    grep -oE 'goal assert!abort-else-EXP009_[A-Za-z0-9_]*-allowed' \
        "$logs/${label}_proof.log" | sort -u > "$logs/${label}_named_goals.txt" || true
    cp "$driver" "$pkg/src/witness.rt"
    find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
    bazel build --jobs=4 //exp009:witness \
        > "$logs/witness_${label}_build.log" 2>&1
    local rc_wbuild=$?
    local rc_wrun=255
    if [ "$rc_wbuild" -eq 0 ]; then
        bazel-bin/exp009/witness > "$logs/witness_${label}_run.log" 2>&1
        rc_wrun=$?
    fi
    {
        echo "typecheck_${label}_rc=$rc_type"
        echo "${label}_proof_rc=$rc_proof"
        echo "${label}_named_goal_count=$(wc -l < "$logs/${label}_named_goals.txt")"
        echo "witness_${label}_build_rc=$rc_wbuild"
        echo "witness_${label}_run_rc=$rc_wrun"
    } >> "$summary"
}

build_variant target "$here/target/impl.rt" "$helper_dir/witness_target.rt"
build_variant safe "$here/safe_control/impl.rt" "$helper_dir/witness_safe.rt"
build_variant near_miss "$here/safe_control/near_miss.rt" "$helper_dir/witness_near_miss.rt"
build_variant deny_all "$here/safe_control/deny_all.rt" "$helper_dir/witness_deny_all.rt"

cat "$summary"
echo "logs saved under $logs"
