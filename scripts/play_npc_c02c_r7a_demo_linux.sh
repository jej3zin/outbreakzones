#!/usr/bin/env bash
# Standalone, deterministic visual homologation of the actual R7a mechanic.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in
  ""|--probe|--repair) ;;
  *) echo "Uso: bash $0 [--probe|--repair]" >&2; exit 2 ;;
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
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-resident-demo.XXXXXXXX")"
mkdir -p "$RUN"/{data,config,cache,logs}
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
echo "AMBIENTE ISOLADO: $RUN"
if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --editor --import --quit >"$RUN/logs/import.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/import.log"; then
  cat "$RUN/logs/import.log"; exit 1
fi
for mode in supply repair; do
  args=(--probe)
  if [[ "$mode" == repair ]]; then args+=(--repair); fi
  if ! timeout 120 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script res://tests/resident_demo.gd -- "${args[@]}" >"$RUN/logs/$mode.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/$mode.log"; then
    cat "$RUN/logs/$mode.log"; exit 1
  fi
  cat "$RUN/logs/$mode.log"
done
echo "Logs: $RUN/logs"
if [[ "${1:-}" == "--probe" ]]; then exit 0; fi
echo "Pressione F6, F7, F8. Não é preciso autorizar cada tarefa. F4 pausa/retoma; F9 volta ao início."
args=()
if [[ "${1:-}" == "--repair" ]]; then args+=(--repair); fi
exec "$GODOT_BIN" --path "$ROOT/OzGame" --script res://tests/resident_demo.gd -- "${args[@]}"
