#!/usr/bin/env bash
# Обновляет картинки меню из снимков галереи: tools/portraits.sh <папка снимков>
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p assets/ui
for name in menu portrait_1 portrait_2 portrait_3; do cp "$1/g-$name.jpg" "assets/ui/$name.jpg"; done
