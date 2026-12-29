#!/usr/bin/env bash
# Бой с боссом полным составом и без каждой роли: по 10 боёв, до 12 одновременно.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh && import_project || exit 1
one() { timeout 50 godot --headless --fixed-fps 60 --path . res://tests/balance/team.tscn -- --seed="$1" --without="$2" 2>&1 | grep -E 'TEAM|SCRIPT ERROR' || echo "FAIL seed=$1 without=$2"; }
export -f one
out=$(for n in $(seq 10); do for role in 0 1 2 3; do echo "$n $role"; done; done | xargs -P 12 -L 1 bash -c 'one "$@"' _)
grep -E 'FAIL|ERROR' <<<"$out" | sort | uniq -c
names=("вся тройка" "без немой" "без глухой" "без слепой")
for role in 0 1 2 3; do
  echo "${names[$role]}: побед $(grep "without=$role win=true" <<<"$out" | wc -l) из 10 · здоровье босса в конце: $(grep "without=$role" <<<"$out" | grep -o 'boss=[0-9]*' | cut -d= -f2 | sort -n | tr '\n' ' ') · секунд: $(grep "without=$role" <<<"$out" | grep -o 'clock=[0-9]*' | cut -d= -f2 | sort -n | tr '\n' ' ')"
done
! grep -qE 'FAIL|ERROR' <<<"$out"
