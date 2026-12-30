#!/usr/bin/env bash
set -u
cd "$HOME/rattle-todo-004/rattle" || exit 1
echo "--- exp008 BUILD ---"
cat exp008/BUILD.bazel
echo "--- exp008 impl ---"
cat exp008/src/impl.rt
echo "--- bool usages in exp007/008 ---"
grep -rn -E 'bool|\&\&|\|\||!' exp008/src exp007r/src exp007r2/src 2>/dev/null | head -60
echo "--- examples grep bool ---"
grep -rln 'bool' examples 2>/dev/null | head -10
