#!/bin/sh
# Rerun the tests-only run until a machine takes it (the owner, 12-02 night: 「排不到就一直排下去」). Stops only when an
# attempt ran steps. A rerun GitHub accepted but gave no job for 25 min (seen 12-03 01:07–02:14: queued, 0 jobs) is
# cancelled and a new run started in its place.
R=lanhaiyue68-wq/esp32
ID=$1
OUT="$TEMP/ci218_forever.txt"
echo "start $(date -u +%H:%M:%SZ)" > "$OUT"
fresh() {
  [ -n "$ID" ] && gh run cancel "$ID" -R $R >> "$OUT" 2>&1
  sleep 20
  N=$(sh "$TEMP/ci218.sh" 2>>"$OUT" | grep -oE "side commit [0-9a-f]+" | cut -d" " -f3)
  ID=""
  for k in 1 2 3 4 5 6 7 8 9 10; do  # the run of that commit, not the newest listed (12-03: the stuck one was picked)
    sleep 6
    ID=$(gh run list -R $R --branch diag212 -L 5 --json databaseId,headSha --jq ".[] | select(.headSha == \"$N\") | .databaseId" | head -1)
    [ -n "$ID" ] && break
  done
  echo "new run $ID at $(date -u +%H:%M:%SZ)" >> "$OUT"
}
[ -z "$ID" ] && fresh
n=0; since=$(date +%s)
while [ $n -lt 300 ]; do
  sleep 60
  ST=$(gh api repos/$R/actions/runs/$ID --jq .status 2>/dev/null)
  [ -z "$ST" ] && continue
  if [ "$ST" != "completed" ]; then
    J=$(gh run view "$ID" -R $R --json jobs --jq '.jobs|length' 2>/dev/null)
    if [ "$J" = "0" ] && [ $(( $(date +%s) - since )) -gt 1500 ]; then
      echo "queued with no job 25 min at $(date -u +%H:%M:%SZ)" >> "$OUT"; fresh; since=$(date +%s); n=$((n + 1))
    fi
    continue
  fi
  STEPS=$(gh run view "$ID" -R $R --json jobs --jq '[.jobs[].steps[]?] | length' 2>/dev/null)
  case "$STEPS" in ''|*[!0-9]*) continue;; esac
  A=$(gh api repos/$R/actions/runs/$ID --jq .run_attempt)
  CONC=$(gh run view "$ID" -R $R --json conclusion --jq .conclusion)
  echo "run $ID attempt $A: $CONC, $STEPS step(s) at $(date -u +%H:%M:%SZ)" >> "$OUT"
  if [ "$STEPS" -gt 0 ]; then break; fi
  gh run rerun "$ID" -R $R >> "$OUT" 2>&1 || fresh
  n=$((n + 1)); since=$(date +%s)
done
echo "done $ID $CONC (tries $n)" >> "$OUT"
tail -3 "$OUT"
