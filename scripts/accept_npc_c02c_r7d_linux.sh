#!/usr/bin/env bash
# Isolated Linux acceptance runner for Outbreak Zones C02c R1–R7d.
# Run from an authorized checkout: bash scripts/accept_npc_c02c_r7d_linux.sh [--play]
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
PLAY=0
case "${1:-}" in
  "") ;;
  --play) PLAY=1 ;;
  *) echo "Uso: bash $0 [--play]" >&2; exit 2 ;;
esac
if (( $# > 1 )); then echo "Apenas uma opção é permitida." >&2; exit 2; fi
test -f "$ROOT/OzGame/project.godot"
if [[ -z "${GODOT_BIN:-}" ]]; then
  if command -v godot >/dev/null 2>&1; then GODOT_BIN="$(command -v godot)"
  elif command -v godot4 >/dev/null 2>&1; then GODOT_BIN="$(command -v godot4)"
  else echo "Godot 4 não encontrado. Defina GODOT_BIN para o executável instalado." >&2; exit 1
  fi
fi
command -v "$GODOT_BIN" >/dev/null
command -v timeout >/dev/null
VERSION="$("$GODOT_BIN" --version)"
case "$VERSION" in 4.*) ;; *) echo "Godot 4 necessário: $VERSION" >&2; exit 1 ;; esac
# No existing player save or configuration is read, overwritten or removed.
RUN="$(mktemp -d "${TMPDIR:-/tmp}/oz-c02c-r7d.XXXXXXXX")"
mkdir -p "$RUN/data" "$RUN/config" "$RUN/cache" "$RUN/logs"
export XDG_DATA_HOME="$RUN/data"
export XDG_CONFIG_HOME="$RUN/config"
export XDG_CACHE_HOME="$RUN/cache"
echo "GODOT: $VERSION"
echo "AMBIENTE ISOLADO: $RUN"
echo "Importando projeto..."
timeout 180 "$GODOT_BIN" --headless --path "$ROOT/OzGame" --editor --import --quit >"$RUN/logs/import.log" 2>&1
if grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/import.log"; then cat "$RUN/logs/import.log"; exit 1; fi
for test in test_npc_checkpoint test_npc_foraging test_npc_rest test_npc_defense test_npc_injuries test_auto_farm test_auto_repair_policy test_auto_repair_behavior test_auto_supply test_auto_resident test_scout_memory test_expedition test_scout_reports test_shelter_treatment_scene test_shelter_base_maintenance test_shelter_construction test_shelter_autonomy_integration; do
  if ! timeout 180 "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT/OzGame" --script "res://tests/$test.gd" >"$RUN/logs/$test.log" 2>&1; then
    cat "$RUN/logs/$test.log"; echo "FAIL $test"; exit 1
  fi
  if grep -Eq 'SCRIPT ERROR:|ERROR:' "$RUN/logs/$test.log"; then cat "$RUN/logs/$test.log"; echo "FAIL $test"; exit 1; fi
  echo "PASS $test"
done
echo "C02c R7d: 17/17 SUÍTES DE ACEITE AUTOMATIZADO PASS"
echo "Logs completos: $RUN/logs"
if (( PLAY )); then
  echo "Abrindo Shelter DEV em ambiente isolado; a homologação física é manual."
  # Keep the isolated save directory available for F5/F9 and later inspection.
  "$GODOT_BIN" --path "$ROOT/OzGame" res://outbreak/outbreak.tscn -- --oz-shelter
else
  echo "Para testar fisicamente, execute novamente com --play."
fi
