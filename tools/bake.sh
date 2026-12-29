#!/usr/bin/env bash
# Лепит модели заново в assets/models (по одной или все сразу, параллельно).
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
names=("$@"); [ $# -gt 0 ] || names=(monkey_body monkey_head monkey_leg {monkey_arm,view_arm}_{l,r}{,_grip,_point} \
  hunter_body hunter_head hunter_jaw hunter_arm_l hunter_arm_r hunter_leg banana sneezer whisper brute_body brute_head brute_leg brute_arm_l brute_arm_r)
pids=(); for name in "${names[@]}"; do
  timeout 100 godot --headless --path . res://tools/bake_models.tscn -- "$name" 2>&1 | grep -E 'вершин|ERROR' & pids+=($!)
done
code=0; for pid in "${pids[@]}"; do wait "$pid" || code=1; done; exit $code
