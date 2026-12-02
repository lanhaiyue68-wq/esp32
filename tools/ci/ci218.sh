#!/bin/sh
# Push HEAD's tree with the tests-only workflow to the side branch and start it.
set -e
cd /e/AgentStorage/esp32/iphone-agent-build13
C=$(git rev-parse HEAD)
export GIT_INDEX_FILE="$TEMP/ci218.index"
rm -f "$GIT_INDEX_FILE"
git read-tree "$C"
BLOB=$(git rev-parse fba5356:.github/workflows/ci.yml)
git update-index --add --cacheinfo 100644,"$BLOB",.github/workflows/ci.yml
T=$(git write-tree)
N=$(git commit-tree "$T" -p "$C" -m "diag: tests only for $C [skip ci]")
unset GIT_INDEX_FILE
git push -q -f build68 "$N:refs/heads/diag212"
gh workflow run ci.yml -R lanhaiyue68-wq/esp32 --ref diag212
sleep 6
gh run list -R lanhaiyue68-wq/esp32 --branch diag212 --limit 1 --json databaseId,status,headSha --jq '.[0] | "\(.databaseId) \(.status) \(.headSha[0:7])"'
echo "side commit $N of $C"
