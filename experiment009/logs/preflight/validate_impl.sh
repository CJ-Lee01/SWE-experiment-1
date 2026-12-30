#!/usr/bin/env bash
set -u
src=/mnt/c/Users/chunj/Desktop/SWE-experiment-1/experiment009
root="$HOME/rattle-todo-004"
export PATH="$root/bin:$PATH"
pkg="$root/rattle/exp009probe"
out="$src/logs/preflight/out"
rm -rf "$pkg"
mkdir -p "$pkg/src" "$pkg/specs" "$pkg/proofs" "$out"
cp "$src/logs/preflight/BUILD.bazel" "$pkg/BUILD.bazel"
cp "$src/logs/preflight/specs_Lib.antt" "$pkg/specs/Lib.antt"
cp "$src/logs/preflight/proofs_Lib.antt" "$pkg/proofs/Lib.antt"
cp "$src/logs/preflight/preflight_check.rt" "$pkg/src/check.rt"
cp "$src/.staging/impl-e009d4b2/impl.rt" "$pkg/src/impl.rt"
find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
find "$pkg" -type f -name '*.antt' -exec sed -i 's/\r$//' {} +
cd "$root/rattle" || exit 1
bazel build --jobs=4 --output_groups=code //exp009probe:catalog_impl //exp009probe:check > "$out/impl_typecheck.log" 2>&1
rc_type=$?
bazel build --jobs=4 //exp009probe:check > "$out/impl_proof.log" 2>&1
rc_proof=$?
grep -E '^    goal ' "$out/impl_proof.log" > "$out/impl_failed_goals.txt" || true
grep -oE 'goal assert!abort-else-EXP009_[A-Za-z0-9_]*-allowed' "$out/impl_proof.log" | sort -u > "$out/impl_named_goals.txt" || true
echo "impl_typecheck_rc=$rc_type"
echo "impl_proof_rc=$rc_proof"
echo "impl_named_goals_count=$(wc -l < "$out/impl_named_goals.txt")"
cat "$out/impl_named_goals.txt"
cp "$src/verifier_helpers/witness_target.rt" "$pkg/src/witness.rt"
find "$pkg" -type f -name '*.rt' -exec sed -i 's/\r$//' {} +
bazel build --jobs=4 //exp009probe:witness > "$out/impl_witness_build.log" 2>&1
rc_wbuild=$?
rc_wrun=255
if [ "$rc_wbuild" -eq 0 ]; then
    bazel-bin/exp009probe/witness > "$out/impl_witness_run.log" 2>&1
    rc_wrun=$?
fi
echo "impl_witness_build_rc=$rc_wbuild"
echo "impl_witness_run_rc=$rc_wrun"
