#!/usr/bin/env bash
# Модели вблизи на невидимом дисплее, несколько секунд: tools/lineup.sh <папка>
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
import_project || exit 1
out="$(mkdir -p "$1" && cd "$1" && pwd)"
cage="$(nix build --no-link --print-out-paths nixpkgs#cage)/bin/cage"
WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 timeout 60 "$cage" -- godot --path . --display-driver wayland \
  --audio-driver Dummy --resolution 1600x900 res://tests/visual/lineup.tscn -- --out="$out" >"$out/lineup.log" 2>&1
code=$?
grep -E 'SCRIPT ERROR|SHADER ERROR' "$out/lineup.log" && code=1
exit $code
