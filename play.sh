#!/usr/bin/env bash
# Запуск игры через установленный Godot. На NixOS готовая сборка из build/linux окно не открывает.
set -euo pipefail
cd "$(dirname "$0")"
source tools/common.sh
./tools/addons.sh
[ -d .godot ] || import_project
exec godot --path . "$@"
