#!/usr/bin/env bash
# Standalone, deterministic visual homologation of the actual R6c mechanic.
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
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-supply-demo.XXXXXXXX")"
mkdir -p "$RUN"/{data,config,cache,logs}
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
echo "AMBIENTE ISOLADO: $RUN"
if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --editor --import --quit >"$RUN/logs/import.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/import.log"; then
  cat "$RUN/logs/import.log"; exit 1
fi
if ! timeout 120 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script res://tests/supply_demo.gd -- --probe >"$RUN/logs/probe.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/probe.log"; then
  cat "$RUN/logs/probe.log"; exit 1
fi
cat "$RUN/logs/probe.log"
echo "Logs: $RUN/logs"
if [[ "${1:-}" == "--probe" ]]; then exit 0; fi
echo "Pressione F6, F3 (água selecionada) e observe a fonte azul, o NPC e a base verde. F9 carrega o cenário salvo (não use F5 para manter o ponto inicial)."
exec "$GODOT_BIN" --path "$ROOT/OzGame" --script res://tests/supply_demo.gd
