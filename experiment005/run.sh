set -eu
cd "$(dirname "$0")"
cbmc=~/rattle-todo-004/bin/cbmc-local/usr/bin/cbmc
for label in A B; do
 (
 cd runs/$label
 cp ../../blind/$label.c subject.c
 cp ../../blind/check.c .
 "$cbmc" --version > environment.txt
 uname -smr >> environment.txt
 for mode in proof coverage; do
   flags="--unwinding-assertions --trace"
   if [ "$mode" = coverage ]; then flags="-DCOVERAGE --cover cover --no-unwinding-assertions"; fi
   echo "timeout 300 $cbmc check.c --64 --unwind 12 $flags" > "$mode.cmd"
   code=0
   { time timeout 300 "$cbmc" check.c --64 --unwind 12 $flags > "$mode.log" 2>&1; } 2>"$mode.time" || code=$?
   echo "$code" >> "$mode.time"
   tail -4 "$mode.log"
 done
 )
done
