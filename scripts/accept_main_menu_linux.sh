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
# Exercise the actual entry scene, rather than bypassing it in scene tests.
run entry-menu.log --quit-after 60 -- --oz-menu
grep -Fx 'OZ_MAIN_MENU_READY' "$RUN/logs/entry-menu.log"
run entry-launcher.log --quit-after 60 -- --oz-outbreak --oz-shelter --oz-menu
grep -Fx 'OZ_MAIN_MENU_READY' "$RUN/logs/entry-launcher.log"
if grep -Fx 'OZ_SHELTER_READY' "$RUN/logs/entry-launcher.log"; then exit 1; fi
run entry-legacy.log --quit-after 60 -- --oz-outbreak --oz-shelter
grep -Fx 'OZ_SHELTER_READY' "$RUN/logs/entry-legacy.log"
if grep -Fx 'OZ_MAIN_MENU_READY' "$RUN/logs/entry-legacy.log"; then exit 1; fi
for conflict in --oz-survival --oz-shelter-perf --oz-outbreak-save-fixture=invalid; do
  code=0
  timeout 30 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --quit-after 60 -- --oz-outbreak --oz-shelter --oz-menu "$conflict" >"$RUN/logs/entry-conflict.log" 2>&1 || code=$?
  [[ "$code" == 1 ]]
  grep -F 'Conflicting menu arguments' "$RUN/logs/entry-conflict.log"
  if grep -E 'OZ_MAIN_MENU_READY|OZ_SHELTER_READY' "$RUN/logs/entry-conflict.log"; then exit 1; fi
done
echo 'OZ_INTERFACE_ENTRY: 6/6 PASS'
# The direct Shelter smoke must not seed the menu test's save profile.
export XDG_DATA_HOME="$RUN/menu-data" XDG_CONFIG_HOME="$RUN/menu-config" XDG_CACHE_HOME="$RUN/menu-cache"
run menu.log --script res://tests/test_main_menu.gd
grep -Fx 'OZ_MAIN_MENU: 54/54 PASS' "$RUN/logs/menu.log"
# A distinct profile so the pause test starts without the main-menu test's save.
export XDG_DATA_HOME="$RUN/pause-data" XDG_CONFIG_HOME="$RUN/pause-config" XDG_CACHE_HOME="$RUN/pause-cache"
run pause.log --script res://tests/test_pause_menu.gd -- --oz-shelter --oz-pause-test
grep -Fx 'OZ_PAUSE_MENU: 21/21 PASS' "$RUN/logs/pause.log"
# Settings use a separate profile to avoid editing player preferences.
export XDG_DATA_HOME="$RUN/settings-data" XDG_CONFIG_HOME="$RUN/settings-config" XDG_CACHE_HOME="$RUN/settings-cache"
run settings.log --script res://tests/test_settings.gd
grep -Fx 'OZ_SETTINGS: 22/22 PASS' "$RUN/logs/settings.log"
# Inventory tests use another clean profile.
export XDG_DATA_HOME="$RUN/inventory-data" XDG_CONFIG_HOME="$RUN/inventory-config" XDG_CACHE_HOME="$RUN/inventory-cache"
run inventory.log --script res://tests/test_inventory_panel.gd -- --oz-shelter --oz-pause-test
grep -Fx 'OZ_INVENTORY: 30/30 PASS' "$RUN/logs/inventory.log"
# Map acceptance runs in its own profile.
export XDG_DATA_HOME="$RUN/map-data" XDG_CONFIG_HOME="$RUN/map-config" XDG_CACHE_HOME="$RUN/map-cache"
run map.log --script res://tests/test_map_panel.gd -- --oz-shelter --oz-pause-test
grep -Fx 'OZ_MAP: 36/36 PASS' "$RUN/logs/map.log"
# Journal acceptance runs in an isolated profile.
export XDG_DATA_HOME="$RUN/journal-data" XDG_CONFIG_HOME="$RUN/journal-config" XDG_CACHE_HOME="$RUN/journal-cache"
run journal.log --script res://tests/test_journal_panel.gd -- --oz-shelter --oz-pause-test
grep -Fx 'OZ_JOURNAL: 41/41 PASS' "$RUN/logs/journal.log"
# Fresh graphical profile; never reuse the generated test save.
export XDG_DATA_HOME="$RUN/play-data" XDG_CONFIG_HOME="$RUN/play-config" XDG_CACHE_HOME="$RUN/play-cache"
if [[ "${1:-}" == "--play" ]]; then
  "$GODOT_BIN" --path "$ROOT/OzGame" -- --oz-outbreak --oz-shelter --oz-menu
fi
echo "Logs: $RUN/logs"
