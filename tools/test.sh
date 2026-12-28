#!/usr/bin/env bash
# Все модульные тесты и самопроверка раннера.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/common.sh
./tools/addons.sh || exit 1
import_project || exit 1
bad="$log_errors"
timeout 60 godot --headless --path . res://tests/run.tscn >.cache/unit.log 2>&1 & unit=$!
timeout 60 godot --headless --path . res://tests/run.tscn -- --selftest >.cache/selftest.log 2>&1 & self=$!
wait $unit; unit_code=$?
wait $self; self_code=$?
cat .cache/unit.log
if grep -qE "$bad" .cache/unit.log; then echo "FAIL: ошибки в журнале тестов"; exit 1; fi
if [ $self_code -ne 1 ] || ! grep -q 'ожидаемое падение' .cache/selftest.log; then
  echo "FAIL: раннер не заметил сломанный тест"; exit 1
fi
echo "selftest ok: сломанный тест замечен"
exit $unit_code
