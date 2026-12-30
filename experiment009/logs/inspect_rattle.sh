#!/usr/bin/env bash
set -u
cd "$HOME/rattle-todo-004/rattle" || exit 1
echo "--- top ---"
ls
echo "--- rt files ---"
find . -maxdepth 4 -name '*.rt' | head -80
echo "--- git ---"
git rev-parse HEAD
echo "--- exp008 ---"
ls -la exp008 2>/dev/null || true
echo "--- bazel version ---"
~/rattle-todo-004/bin/bazel --version
