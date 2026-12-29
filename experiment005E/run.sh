set -eu
cd "$(dirname "$0")"
cbmc=~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc
for l in a b; do
 for mode in base policy defined cover; do
 flags="--unwinding-assertions --trace"
 case $mode in
 policy) flags="$flags --no-standard-checks -DPOLICY";;
 defined) flags="$flags -DDEFINED";;
 cover) flags="-DCOVER -DDEFINED --cover cover --no-unwinding-assertions";;
 esac
 if [ "$l" = b ]; then flags="$flags -DFIX"; fi
 rc=0
 { time timeout 90 "$cbmc" model.c $flags > "$l-$mode.log" 2>&1; } 2>"$l-$mode.time" || rc=$?
 echo "$rc" >> "$l-$mode.time"
 echo "$l $mode $rc"
 tail -2 "$l-$mode.log"
 done
done