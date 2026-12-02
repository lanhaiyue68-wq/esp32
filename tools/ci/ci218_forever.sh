#!/bin/sh
# Rerun the tests-only run until a machine takes it (the owner, 12-02 night: 「排不到就一直排下去」). Stops only when an
# attempt ran steps. A rerun GitHub accepted but gave no job for 25 min (seen 12-03 01:07–02:14: queued, 0 jobs) is
# cancelled and a new run started in its place.
R=lanhaiyue68-wq/esp32
ID=$1
OUT="$TEMP/ci218_forever.txt"
echo "start $(date -u +%H:%M:%SZ)" > "$OUT"
# one loop at a time: a loop started later takes over, the older one leaves (12-03: loops "stopped" from the app
# went on in the background, each starting runs of its own)
echo $$ > "$TEMP/ci218_forever.pid"
fresh() {
  [ -n "$ID" ] && gh run cancel "$ID" -R $R >> "$OUT" 2>&1
  sleep 20
  # gh prints the new run's address (…/actions/runs/<id>); the newest listed is not it (12-03: the stuck one was picked)
  ID=$(sh "$TEMP/ci218.sh" 2>&1 | tee -a "$OUT" | grep -oE "actions/runs/[0-9]+" | head -1 | cut -d/ -f3)
  echo "new run $ID at $(date -u +%H:%M:%SZ)" >> "$OUT"
}
[ -z "$ID" ] && fresh
n=0; since=$(date +%s)
while [ $n -lt 300 ]; do
  sleep 60
  [ "$(cat "$TEMP/ci218_forever.pid" 2>/dev/null)" = "$$" ] || exit 0
  ST=$(gh api repos/$R/actions/runs/$ID --jq .status 2>/dev/null)
  [ -z "$ST" ] && continue
  if [ "$ST" != "completed" ]; then
    J=$(gh run view "$ID" -R $R --json jobs --jq '.jobs|length' 2>/dev/null)
    if [ "$ST" = "queued" ] && [ "$J" = "0" ] && [ $(( $(date +%s) - since )) -gt 1500 ]; then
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
