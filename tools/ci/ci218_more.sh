#!/bin/sh
# Keep the tests-only run going: wait out the attempt in the queue, rerun while no machine took it, at most 10 more reruns.
R=lanhaiyue68-wq/esp32
ID=${1:-46890852670}
OUT="$TEMP/ci218_more.txt"
: > "$OUT"
n=0
while :; do
  gh run watch "$ID" -R $R --interval 30 > /dev/null 2>&1
  A=$(gh api repos/$R/actions/runs/$ID --jq .run_attempt)
  STEPS=$(gh run view "$ID" -R $R --json jobs --jq '[.jobs[].steps[]?] | length')
  CONC=$(gh run view "$ID" -R $R --json conclusion --jq .conclusion)
  echo "attempt $A: $CONC, $STEPS step(s) at $(date -u +%H:%M:%SZ)" >> "$OUT"
  if [ "$STEPS" != "0" ] || [ $n -ge 10 ]; then break; fi
  gh run rerun "$ID" -R $R >> "$OUT" 2>&1
  n=$((n + 1))
  sleep 15
done
echo "done $ID $CONC (reruns $n)" >> "$OUT"
tail -4 "$OUT"
