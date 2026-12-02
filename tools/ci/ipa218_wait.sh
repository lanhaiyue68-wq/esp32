#!/bin/sh
# Wait for build 218's unsigned IPA (uploaded before the unit tests), rerunning while no machine takes the build.
R=lanhaiyue68-wq/esp32
ID=$1
OUT="$TEMP/ipa218_wait.txt"
echo "start $ID $(date -u +%H:%M:%SZ)" > "$OUT"
n=0
while [ $n -lt 300 ]; do
  sleep 60
  ART=$(gh api repos/$R/actions/runs/$ID/artifacts --jq '.artifacts[] | select(.name=="IPhoneAgent-unsigned-ipa") | .id' 2>/dev/null | head -1)
  if [ -n "$ART" ]; then echo "artifact $ART at $(date -u +%H:%M:%SZ)" >> "$OUT"; break; fi
  ST=$(gh api repos/$R/actions/runs/$ID --jq .status 2>/dev/null)
  [ "$ST" = "completed" ] || continue
  STEPS=$(gh run view "$ID" -R $R --json jobs --jq '[.jobs[].steps[]?] | length' 2>/dev/null)
  CONC=$(gh run view "$ID" -R $R --json conclusion --jq .conclusion 2>/dev/null)
  echo "run $ID: $CONC, $STEPS step(s) at $(date -u +%H:%M:%SZ)" >> "$OUT"
  if [ "$STEPS" = "0" ]; then gh run rerun "$ID" -R $R >> "$OUT" 2>&1; n=$((n + 1)); sleep 30; continue; fi
  break
done
tail -2 "$OUT"
