#!/usr/bin/env bash
# Рисует плакаты из tools/posters/*.svg в assets/posters/*.jpg.
set -euo pipefail
cd "$(dirname "$0")/.."
nix shell nixpkgs#librsvg nixpkgs#imagemagick -c bash -c '
  for f in tools/posters/*.svg; do n=$(basename "$f" .svg); (rsvg-convert "$f" -o "/tmp/$$-$n.png" && magick "/tmp/$$-$n.png" -quality 88 "assets/posters/$n.jpg" && rm "/tmp/$$-$n.png") & done; wait'
