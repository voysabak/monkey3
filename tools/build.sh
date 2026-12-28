#!/usr/bin/env bash
# Сборка Linux и Windows в build/. Шаблоны экспорта берутся из nixpkgs в .cache/.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
source tools/common.sh
./tools/addons.sh
version=$(godot --version | grep -oE '^[0-9.]+\.stable')
mkdir -p .cache "$shared_cache" build/linux build/windows
[ -e "$shared_cache/templates" ] || nix build -o "$shared_cache/templates" 'nixpkgs#godotPackages.export-templates-bin'
templates="$shared_cache/templates/share/godot/export_templates/$version"
[ -d "$templates" ] || { echo "Нет шаблонов для $version: удалите .cache/shared/templates и повторите"; exit 1; }
import_project
pack() { # платформа, пресет, файл
  mkdir -p ".cache/xdg-$1/godot/export_templates"
  ln -sfn "$templates" ".cache/xdg-$1/godot/export_templates/$version"
  rm -f "$3"
  XDG_DATA_HOME="$root/.cache/xdg-$1" timeout 110 godot --headless --path . --export-release "$2" "$3" >".cache/build-$1.log" 2>&1 \
    && [ -s "$3" ] && ! grep -E '^ERROR|SCRIPT ERROR' ".cache/build-$1.log" \
    || { cat ".cache/build-$1.log"; echo "FAIL: $1"; return 1; }
  echo "ok: $3"
}
pack linux Linux build/linux/three-monkeys.x86_64 & a=$!
pack windows Windows build/windows/three-monkeys.exe & b=$!
code=0; wait $a || code=1; wait $b || code=1
exit $code
