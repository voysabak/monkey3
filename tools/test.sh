#!/usr/bin/env bash
# Все модульные тесты и самопроверка раннера.
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p .cache
bad='SCRIPT ERROR|Parse Error|Failed to load|^ERROR:|^WARNING:'
timeout 60 godot --headless --path . --import >.cache/import.log 2>&1 || { cat .cache/import.log; exit 1; }
if grep -E "$bad" .cache/import.log; then echo "FAIL: ошибки импорта"; exit 1; fi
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
