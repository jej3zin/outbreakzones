#!/usr/bin/env bash
# Standalone, deterministic visual homologation of the actual R7d mechanic.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in
  ""|--probe) ;;
  *) echo "Uso: bash $0 [--probe]" >&2; exit 2 ;;
esac
if (( $# > 1 )); then exit 2; fi
if [[ -z "${GODOT_BIN:-}" ]]; then
  if command -v godot >/dev/null 2>&1; then GODOT_BIN="$(command -v godot)"
  elif command -v godot4 >/dev/null 2>&1; then GODOT_BIN="$(command -v godot4)"
  else echo "Godot 4 não encontrado. Defina GODOT_BIN." >&2; exit 1; fi
fi
test -f "$ROOT/OzGame/project.godot"
command -v "$GODOT_BIN" >/dev/null
command -v timeout >/dev/null
VERSION="$("$GODOT_BIN" --version)"
echo "GODOT: $VERSION"
case "$VERSION" in 4.*) ;; *) echo "Godot 4 necessário." >&2; exit 1 ;; esac
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-reports-demo.XXXXXXXX")"
mkdir -p "$RUN"/{data,config,cache,logs}
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
echo "AMBIENTE ISOLADO: $RUN"
if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --editor --import --quit >"$RUN/logs/import.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/import.log"; then
  cat "$RUN/logs/import.log"; exit 1
fi
if ! timeout 180 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script res://tests/scout_reports_demo.gd -- --probe >"$RUN/logs/reports.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/reports.log"; then
  cat "$RUN/logs/reports.log"; exit 1
fi
cat "$RUN/logs/reports.log"
echo "Logs: $RUN/logs"
if [[ "${1:-}" == "--probe" ]]; then exit 0; fi
echo "Dois NPCs vinculados. Observe o receptor receber uma fonte e um alerta de perigo. F9 reinicia."
exec "$GODOT_BIN" --path "$ROOT/OzGame" --script res://tests/scout_reports_demo.gd
