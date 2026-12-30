#!/usr/bin/env bash
set -u
src=/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009/logs/preflight
root="$HOME/rattle-todo-004"
export PATH="$root/bin:$PATH"
pkg="$root/rattle/exp009probe"
out="$src/out"
rm -rf "$pkg" "$out"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs" "$out"
cp "$src/BUILD.bazel" "$pkg/BUILD.bazel"
cp "$src/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$src/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$src/preflight_check.rt" "$pkg/src/check.rt"
cd "$root/rattle" || exit 1

build_variant () {
    local label="$1"
    local impl="$2"
    cp "$src/$impl" "$pkg/src/impl.rt"
    find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
    find "$pkg" -type f -name '*.antt' -exec sed -i 's/\r$//' {} +
    bazel build --jobs=4 --output_groups=code //exp009probe:catalog_impl //exp009probe:check > "$out/typecheck_${label}.log" 2>&1
    local rc_type=$?
    bazel build --jobs=4 //exp009probe:check > "$out/proof_${label}.log" 2>&1
    local rc_proof=$?
    grep -E '^    goal ' "$out/proof_${label}.log" > "$out/failed_${label}.txt" || true
    echo "${label}: typecheck_rc=${rc_type} proof_rc=${rc_proof} failed_goals=$(wc -l < "$out/failed_${label}.txt")"
}

build_variant target target_impl.rt
build_variant safe safe_impl.rt
build_variant near_miss near_miss_impl.rt
build_variant deny_all deny_all_impl.rt
