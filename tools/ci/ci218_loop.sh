#!/bin/sh
# Start the tests-only run for HEAD and rerun it until a machine actually takes it (a run cancelled with no steps had none).
R=lanhaiyue68-wq/esp32
OUT="$TEMP/ci218_loop.txt"
sh "$TEMP/ci218.sh" > "$OUT" 2>&1
ID=$(grep -oE "^[0-9]{8,}" "$OUT" | head -1)
echo "run $ID" >> "$OUT"
i=1
while [ $i -le 10 ]; do
  gh run watch "$ID" -R $R --interval 30 > /dev/null 2>&1
  STEPS=$(gh run view "$ID" -R $R --json jobs --jq '[.jobs[].steps[]?] | length')
  CONC=$(gh run view "$ID" -R $R --json conclusion --jq .conclusion)
  echo "attempt $i: $CONC, $STEPS step(s) at $(date -u +%H:%M:%SZ)" >> "$OUT"
  if [ "$STEPS" != "0" ]; then break; fi
  gh run rerun "$ID" -R $R >> "$OUT" 2>&1
  sleep 15
  i=$((i + 1))
done
echo "done $ID $CONC" >> "$OUT"
tail -4 "$OUT"
