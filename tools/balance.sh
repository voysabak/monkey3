#!/usr/bin/env bash
# Сравнивает команды глухой и молчание: по 10 матчей.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
for batch in 0 5; do for n in 1 2 3 4 5; do for mode in "" --silent; do
  timeout 50 godot --headless --fixed-fps 60 --path . res://tests/balance/commands.tscn -- --seed=$((batch + n)) $mode 2>&1 | grep -E 'COMMANDS|SCRIPT ERROR' &
done; done; wait; done
