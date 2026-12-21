#!/usr/bin/env bash
# Standalone, deterministic visual homologation of the actual R7b mechanic.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in
  ""|--probe|--danger) ;;
  *) echo "Uso: bash $0 [--probe|--danger]" >&2; exit 2 ;;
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
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-scout-demo.XXXXXXXX")"
mkdir -p "$RUN"/{data,config,cache,logs}
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
echo "AMBIENTE ISOLADO: $RUN"
if ! timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --editor --import --quit >"$RUN/logs/import.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/import.log"; then
  cat "$RUN/logs/import.log"; exit 1
fi
for mode in discovery danger; do
  args=(--probe)
  if [[ "$mode" == danger ]]; then args+=(--danger); fi
  if ! timeout 120 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script res://tests/scout_memory_demo.gd -- "${args[@]}" >"$RUN/logs/$mode.log" 2>&1 || grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/$mode.log"; then
    cat "$RUN/logs/$mode.log"; exit 1
  fi
  cat "$RUN/logs/$mode.log"
done
echo "Logs: $RUN/logs"
if [[ "${1:-}" == "--probe" ]]; then exit 0; fi
echo "Pressione F6, F7, F8. Não é preciso autorizar cada tarefa. Observe a descoberta de fontes. F4 pausa; F9 volta ao início."
args=()
if [[ "${1:-}" == "--danger" ]]; then args+=(--danger); fi
exec "$GODOT_BIN" --path "$ROOT/OzGame" --script res://tests/scout_memory_demo.gd -- "${args[@]}"
