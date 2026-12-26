#!/usr/bin/env bash
# Read-only presentation acceptance; isolated player data and no installation.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in ""|--play) ;; *) echo "Uso: bash $0 [--play]" >&2; exit 2 ;; esac
(( $# <= 1 )) || exit 2
if [[ -z "${GODOT_BIN:-}" ]]; then
  GODOT_BIN="$(command -v godot || command -v godot4 || true)"
fi
[[ -n "$GODOT_BIN" ]] && command -v "$GODOT_BIN" >/dev/null || { echo "Defina GODOT_BIN para Godot 4." >&2; exit 1; }
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-industrial-hud.XXXXXXXX")"
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
mkdir -p "$RUN/logs"
echo "Ambiente isolado: $RUN"
"$GODOT_BIN" --version
run() {
  local log="$1"; shift
  if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" "$@" >"$RUN/logs/$log" 2>&1; then
    cat "$RUN/logs/$log"; return 1
  fi
  if grep -E 'SCRIPT ERROR:|^ERROR:' "$RUN/logs/$log"; then return 1; fi
}
run import.log --editor --import --quit
run hud.log --script res://tests/test_industrial_hud.gd
grep -Fx 'OZ_INDUSTRIAL_HUD: 14/14 PASS' "$RUN/logs/hud.log"
run integration.log --script res://tests/test_industrial_hud_integration.gd -- --oz-shelter --oz-hud-test
grep -Fx 'OZ_INDUSTRIAL_HUD_INTEGRATION: 10/10 PASS' "$RUN/logs/integration.log"
echo "Logs: $RUN/logs"
if [[ "${1:-}" == "--play" ]]; then
  "$GODOT_BIN" --path "$ROOT/OzGame" res://outbreak/outbreak.tscn -- --oz-shelter
fi
