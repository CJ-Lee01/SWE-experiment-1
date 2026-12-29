set -eu
cd "$(dirname "$0")"
test "$(sha256sum writer/spec.md | cut -d" " -f1)" = "$(tr -d "\r\n" < frozen.sha256 | tr A-F a-f)"
cbmc=~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc
for l in A B; do
(
cd "$l"
cp "../../experiment005/runs/$l/subject.c" original.c
sed '/buffer\[data\] = 1;/i\            CHECK(data);' original.c > subject.c
for m in baseline explicit cover; do
 flags="--unwinding-assertions --trace"
 case "$m" in
 explicit) flags="$flags --no-standard-checks -DEXPLICIT";;
 cover) flags="--cover cover --no-unwinding-assertions -DCOVER";;
 esac
 echo "$cbmc ../harness.c -I. --64 --unwind 12 $flags" > "$m.cmd"
 rc=0
 { time timeout 300 "$cbmc" ../harness.c -I. --64 --unwind 12 $flags > "$m.log" 2>&1; } 2>"$m.time" || rc=$?
 echo "$rc" >> "$m.time"
 tail -3 "$m.log"
done
)
done
bash rattle.sh
