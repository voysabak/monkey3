#!/usr/bin/env bash
# Ставит аддоны закреплённых версий в addons/ (только Linux и Windows x86_64).
# Сами файлы в Git не хранятся; архивы сверяются по SHA-256.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
stamp="godotsteam-4.24 twovoip-4.0"
[ "$(cat addons/.versions 2>/dev/null || true)" = "$stamp" ] && exit 0
mkdir -p "$shared_cache" .cache

fetch() { # файл, sha256, адрес
  local file="$shared_cache/$1"
  if ! echo "$2  $file" | sha256sum -c --status 2>/dev/null; then
    curl -fsSL --max-time 110 -o "$file.part" "$3"
    echo "$2  $file.part" | sha256sum -c --status || { echo "FAIL: не та контрольная сумма $1"; exit 1; }
    mv "$file.part" "$file"
  fi
}
fetch godotsteam-4.24.zip d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7 \
  https://codeberg.org/godotsteam/godotsteam/releases/download/v4.24-gde/godotsteam-4.24-gdextension-plugin-4.4.zip &
one=$!
fetch twovoip-4.0.zip 119311867299ac81fbdda6be5e19465b3267e546a19dc61b5b0495c03e37bf01 \
  https://github.com/goatchurchprime/two-voip-godot-4/releases/download/v4.0/TwoVoIP.zip &
two=$!
wait $one; wait $two

unzip_cmd=(unzip); command -v unzip >/dev/null || unzip_cmd=(nix shell nixpkgs#unzip -c unzip)
tmp=$(mktemp -d .cache/addons.XXXXXX)
"${unzip_cmd[@]}" -q "$shared_cache/godotsteam-4.24.zip" -d "$tmp/gs"
"${unzip_cmd[@]}" -q "$shared_cache/twovoip-4.0.zip" 'project/addons/twovoip/*' -d "$tmp/tv"
gs=addons/godotsteam tv=addons/twovoip
mkdir -p $gs $tv/libs
cp "$tmp/gs/$gs"/{godotsteam.gdextension,license.md} $gs/
cp -r "$tmp/gs/$gs"/{linux64,win64} $gs/
cp "$tmp/tv/project/$tv/twovoip.gdextension" $tv/
cp "$tmp/tv/project/$tv"/libs/libtwovoip.{linux,windows}.*x86_64.* $tv/libs/
rm -rf -- "$tmp"
echo "$stamp" > addons/.versions
echo "ok: $stamp"
