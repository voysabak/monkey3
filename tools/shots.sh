#!/usr/bin/env bash
# Снимки экрана всех ролей на невидимом дисплее: tools/shots.sh <папка>
set -uo pipefail
cd "$(dirname "$0")/.."
out="$(mkdir -p "$1" && cd "$1" && pwd)"
cage="$(nix build --no-link --print-out-paths nixpkgs#cage)/bin/cage"
pids=()
for role in 0 1 2 3; do
  WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 timeout 60 "$cage" -- godot --path . --display-driver wayland \
    --audio-driver Dummy --resolution 1600x900 res://tests/visual/shots.tscn -- --role=$role --out="$out" >"$out/$role.log" 2>&1 & pids+=($!)
done
mkdir -p "$out/fast"
for part in actions rooms; do
  WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 timeout 60 "$cage" -- godot --path . --display-driver wayland \
    --audio-driver Dummy --resolution 1600x900 res://tests/visual/gallery.tscn -- --out="$out" --part=$part >"$out/gallery-$part.log" 2>&1 & pids+=($!)
  WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 timeout 60 "$cage" -- godot --path . --display-driver wayland \
    --audio-driver Dummy --resolution 1600x900 res://tests/visual/gallery.tscn -- --out="$out/fast" --part=$part --fast >"$out/gallery-fast-$part.log" 2>&1 & pids+=($!)
done
code=0; for pid in "${pids[@]}"; do wait "$pid" || { echo "запуск не завершился: код $?"; code=1; }; done
grep -hE 'SCRIPT ERROR|SHADER ERROR|^ERROR' "$out"/*.log | grep -v shader_cache | sort | uniq -c && code=1
exit $code
