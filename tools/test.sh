#!/usr/bin/env bash
# Все модульные тесты и самопроверка раннера.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh || exit 1
import_project || exit 1
bad="$log_errors"
timeout 60 godot --headless --fixed-fps 60 --path . res://tests/run.tscn >.cache/unit.log 2>&1 & unit=$!
timeout 60 godot --headless --fixed-fps 60 --path . res://tests/run.tscn -- --selftest >.cache/selftest.log 2>&1 & self=$!
timeout 60 godot --headless --fixed-fps 60 --path . res://tests/flow/flow.tscn >.cache/flow.log 2>&1 & flow=$!
wait $unit; unit_code=$?
wait $self; self_code=$?
wait $flow; flow_code=$?
cat .cache/unit.log
grep -E "^FLOW|^FAIL|$bad" .cache/flow.log
if grep -hE "$bad" .cache/unit.log .cache/flow.log | grep -v "ObjectDB instance"; then echo "FAIL: ошибки в журнале тестов"; exit 1; fi
if [ $self_code -ne 1 ] || ! grep -q 'ожидаемое падение' .cache/selftest.log; then
  echo "FAIL: раннер не заметил сломанный тест"; exit 1
fi
echo "selftest ok: сломанный тест замечен"
exit $((unit_code || flow_code))
