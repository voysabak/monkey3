# Общие функции скриптов. Подключается через source из корня проекта.
main_root="$(cd "$(git rev-parse --git-common-dir)/.." && pwd)"   # общий кэш для всех worktree
shared_cache="$main_root/.cache/shared"
log_errors='SCRIPT ERROR|Parse Error|Failed to load|^ERROR:|^WARNING:'

import_project() {
  mkdir -p .cache
  if [ ! -d .godot ]; then
    # Godot 4.7.2 падает (SIGABRT) при генерации справки к GDExtension на чистом кэше.
    # Повторный импорт проходит, поэтому результат проверяется только по нему.
    timeout 60 godot --headless --path . --import >.cache/import-first.log 2>&1 || true
  fi
  if ! timeout 60 godot --headless --path . --import >.cache/import.log 2>&1 \
      || grep -E "$log_errors" .cache/import.log; then
    cat .cache/import.log; echo "FAIL: импорт проекта"; return 1
  fi
}
