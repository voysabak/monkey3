#!/usr/bin/env bash
# Сравнивает команды глухой и молчание: по 10 матчей, до 12 одновременно.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
one() { timeout 50 godot --headless --fixed-fps 60 --path . res://tests/balance/commands.tscn -- --seed="$1" $2 2>&1 | grep -E 'COMMANDS|SCRIPT ERROR'; }
export -f one
for n in $(seq 10); do echo "$n"; echo "$n --silent"; done | xargs -P 12 -L 1 bash -c 'one "$@"' _
