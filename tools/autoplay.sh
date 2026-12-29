#!/usr/bin/env bash
# 20 полных матчей ботов, по 10 одновременно. Проверяет, что матч всегда завершается без ошибок.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
one() {
  local log=".cache/autoplay-$1.log"
  timeout 50 godot --headless --fixed-fps 60 --path . -- --autoplay --seed="$1" >"$log" 2>&1
  if ! grep '^MATCH' "$log" || grep -E 'SCRIPT ERROR|^ERROR:' "$log"; then echo "FAIL seed=$1"; return 1; fi
}
code=0
for batch in 0 10; do
  pids=(); for n in 1 2 3 4 5 6 7 8 9 10; do one $((batch + n)) & pids+=($!); done
  for pid in "${pids[@]}"; do wait "$pid" || code=1; done
done
exit $code
