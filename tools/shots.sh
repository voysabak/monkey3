#!/usr/bin/env bash
# Снимки экрана на невидимом дисплее, частями по 4: tools/shots.sh <папка> [часть...]
# Части: menu, fight-1..3, rooms-1..3, tricks-1, actions, models, fast-actions, fast-models. Без имён — все.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
import_project || exit 1
export out="$(mkdir -p "$1/fast" && cd "$1" && pwd)"; shift
export cage="$(nix build --no-link --print-out-paths nixpkgs#cage)/bin/cage"
part() {
  local scene=shots args
  case $1 in
    menu) args="--role=0" ;;
    fight-*|rooms-*|tricks-*) args="--role=${1#*-} --part=${1%-*}" ;;
    actions) scene=gallery; args="--part=actions" ;;
    models) scene=gallery; args="--part=rooms" ;;
    fast-actions) scene=gallery; args="--part=actions --fast" ;;
    fast-models) scene=gallery; args="--part=rooms --fast" ;;
  esac
  local to="$out"; [[ $1 == fast-* ]] && to="$out/fast"
  WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 timeout 90 "$cage" -- godot --path . --display-driver wayland \
    --audio-driver Dummy --resolution 1600x900 "res://tests/visual/$scene.tscn" -- $args --out="$to" >"$out/$1.log" 2>&1 \
    || { echo "FAIL: $1 не завершилась"; return 1; }
}
export -f part
parts=("$@"); [ $# -gt 0 ] || parts=(menu {fight,rooms}-{1,2,3} tricks-1 actions models fast-actions fast-models)
# Видеокарта одна: больше четырёх сразу только мешают друг другу.
printf '%s\n' "${parts[@]}" | xargs -P 4 -I{} bash -c 'part {}'; code=$?
for name in "${parts[@]}"; do grep -hE 'SCRIPT ERROR|SHADER ERROR|^ERROR' "$out/$name.log" | grep -v shader_cache; done | sort | uniq -c | grep . && code=1
exit $code
