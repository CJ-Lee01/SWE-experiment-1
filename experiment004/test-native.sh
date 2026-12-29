#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
exe=$PWD/todos
tmp=$(mktemp -d)
trap 'rm -f "$tmp/todos.db" "$tmp/todos.db-journal" "$tmp/expected" "$tmp/actual"; rmdir "$tmp"' EXIT
cd "$tmp"
"$exe" list > actual
test ! -s actual
for title in 'Buy milk' "O'Brien; -- ? 漢字" ' Keep "quotes" ' 'Buy milk'; do
    "$exe" add "$title"
    printf '%s\n' "$title" >> expected
done
for invalid in ' ' ''; do
    if "$exe" add "$invalid"; then exit 1; fi
done
if "$exe" add one two; then exit 1; fi
if "$exe" list extra; then exit 1; fi
"$exe" list > actual
diff -u expected actual
test "$(head -c 15 todos.db)" = "SQLite format 3"
echo 'Native CLI persistence, literal titles, duplicates and invalid input passed.'

