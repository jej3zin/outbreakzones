#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in ""|--play) ;; *) echo "Uso: bash $0 [--play]" >&2; exit 2 ;; esac
(( $# <= 1 )) || exit 2
GODOT_BIN="${GODOT_BIN:-$(command -v godot || command -v godot4 || true)}"
[[ -n "$GODOT_BIN" ]] && command -v "$GODOT_BIN" >/dev/null || { echo "Defina GODOT_BIN para Godot 4." >&2; exit 1; }
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-main-menu.XXXXXXXX")"
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
mkdir -p "$RUN/logs"
echo "Ambiente isolado: $RUN"
run() {
  local log="$1"; shift
  if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" "$@" >"$RUN/logs/$log" 2>&1; then
    cat "$RUN/logs/$log"; return 1
  fi
  if grep -E 'SCRIPT ERROR:|^ERROR:' "$RUN/logs/$log"; then return 1; fi
}
run import.log --editor --import --quit
run menu.log --script res://tests/test_main_menu.gd
grep -Fx 'OZ_MAIN_MENU: 17/17 PASS' "$RUN/logs/menu.log"
# Fresh graphical profile; never reuse the generated test save.
export XDG_DATA_HOME="$RUN/play-data" XDG_CONFIG_HOME="$RUN/play-config" XDG_CACHE_HOME="$RUN/play-cache"
if [[ "${1:-}" == "--play" ]]; then
  "$GODOT_BIN" --path "$ROOT/OzGame" -- --oz-menu
fi
echo "Logs: $RUN/logs"
