#!/usr/bin/env bash
# Isolated candidate acceptance; never installs or publishes anything.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
case "${1:-}" in ""|--play) ;; *) echo "Uso: bash $0 [--play]" >&2; exit 2 ;; esac
(( $# <= 1 )) || exit 2
export GODOT_BIN="${GODOT_BIN:-$(command -v godot || command -v godot4 || true)}"
[[ -n "$GODOT_BIN" ]] && command -v "$GODOT_BIN" >/dev/null || { echo "Defina GODOT_BIN para Godot 4." >&2; exit 1; }
bash "$ROOT/scripts/accept_main_menu_linux.sh"
bash "$ROOT/scripts/accept_industrial_hud_linux.sh"
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-interface-candidate.XXXXXXXX")"
export XDG_DATA_HOME="$RUN/data" XDG_CONFIG_HOME="$RUN/config" XDG_CACHE_HOME="$RUN/cache"
echo "Ambiente isolado: $RUN"
if ! timeout 180 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script res://tests/test_shelter_treatment_scene.gd >"$RUN/treatment.log" 2>&1; then
  cat "$RUN/treatment.log"; exit 1
fi
if grep -E 'SCRIPT ERROR:|^ERROR:' "$RUN/treatment.log"; then exit 1; fi
grep -Fx 'OZ_SHELTER_TREATMENT_SCENE_PASS' "$RUN/treatment.log"
grep -F 'OZ_SHELTER_TREATMENT_SCENE_TESTS:' "$RUN/treatment.log"
echo 'OZ_INTERFACE_CANDIDATE_PASS'
if [[ "${1:-}" == "--play" ]]; then
  export XDG_DATA_HOME="$RUN/play-data" XDG_CONFIG_HOME="$RUN/play-config" XDG_CACHE_HOME="$RUN/play-cache"
  "$GODOT_BIN" --path "$ROOT/OzGame" -- --oz-outbreak --oz-shelter --oz-menu
fi
