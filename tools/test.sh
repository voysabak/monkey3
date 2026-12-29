#!/usr/bin/env bash
# Все проверки правил, путь игрока за три роли и самопроверка раннера.
# Части независимы и идут одновременно: у каждой свой процесс и свой журнал.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh || exit 1
import_project || exit 1
PARTS=4
run() { timeout 60 godot --headless --fixed-fps 60 --path . "$1" -- "${@:3}" >".cache/$2.log" 2>&1; }
rm -f .cache/unit-*.log .cache/flow-*.log
names=(); pids=()
for n in $(seq $PARTS); do run res://tests/run.tscn "unit-$n" --part="$n/$PARTS" & names+=("unit-$n"); pids+=($!); done
for role in 1 2 3; do run res://tests/flow/flow.tscn "flow-$role" --role="$role" & names+=("flow-$role"); pids+=($!); done
run res://tests/run.tscn selftest --selftest & self=$!
code=0
for i in "${!pids[@]}"; do
  wait "${pids[$i]}" || { echo "FAIL: часть ${names[$i]}"; code=1; }
  # Часть без строки итога считается провалом: значит, она оборвалась.
  grep -qE '^RESULT|^FLOW' ".cache/${names[$i]}.log" || { echo "FAIL: ${names[$i]} без итога"; code=1; }
done
wait $self; self_code=$?
grep -hE '^FAIL' .cache/unit-*.log .cache/flow-*.log
awk -F'[= ]' '/^RESULT/{t+=$3; f+=$5} END{print "RESULT total=" t " failed=" f}' .cache/unit-*.log
awk -F'[= ]' '/^FLOW/{t+=$3; f+=$5} END{print "FLOW checks=" t " failed=" f}' .cache/flow-*.log
if grep -hE "$log_errors" .cache/unit-*.log .cache/flow-*.log | grep -v "ObjectDB instance"; then echo "FAIL: ошибки в журнале тестов"; code=1; fi
if [ $self_code -ne 1 ] || ! grep -q 'ожидаемое падение' .cache/selftest.log; then
  echo "FAIL: раннер не заметил сломанный тест"; exit 1
fi
echo "selftest ok: сломанный тест замечен"
exit $code
