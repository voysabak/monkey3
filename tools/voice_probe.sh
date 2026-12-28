#!/usr/bin/env bash
# Замер голоса: 4 пары копий игры одновременно (два кодека, чистая и плохая сеть), ~25 с.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
run() { timeout 45 godot --headless --path . res://tests/net/voice_probe.tscn -- "$@" 2>&1 | grep -E 'SEND|RECV|FAIL|ERROR|WARNING'; return "${PIPESTATUS[0]}"; }
pids=(); port=24600
for codec in opus pcm; do for net in good bad; do
  port=$((port + 1)); extra=(); [ $net = bad ] && extra=(bad)
  run role=recv codec=$codec port=$port "${extra[@]}" & pids+=($!)
  run role=send codec=$codec port=$port "${extra[@]}" & pids+=($!)
done; done
code=0; for pid in "${pids[@]}"; do wait "$pid" || code=1; done
exit $code
