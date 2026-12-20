#!/usr/bin/env bash
# Manual graphical acceptance. Use only with the two reviewed Actions ZIP digests.
set -Eeuo pipefail
umask 077
[[ $# == 5 && $1 =~ ^[0-9a-f]{40}$ && $2 =~ ^[0-9]+$ && $3 =~ ^[0-9a-f]{64}$ && $4 =~ ^[0-9]+$ && $5 =~ ^[0-9a-f]{64}$ ]] || {
    echo "Uso: bash $0 REVISAO ID_LAUNCHER SHA256_ZIP_LAUNCHER ID_SHELTER SHA256_ZIP_SHELTER" >&2
    exit 2
}
[[ $(uname -sm) == 'Linux x86_64' && $EUID != 0 ]]
revision=$1
root=$(mktemp -d "$HOME/OZ-H07b-R5-XXXXXXXX")
echo "Perfil temporário preservado em $root"
cd "$root"
fetch_package() {
    local label=$1 id=$2 digest=$3
    gh api "repos/jej3zin/outbreakzones/actions/artifacts/$id/zip" > "$label.zip"
    printf '%s  %s.zip\n' "$digest" "$label" | sha256sum -c -
    unzip -q "$label.zip" -d "$label"
    (cd "$label" && sha256sum --strict -c SHA256SUMS.txt)
}
fetch_package launcher "$2" "$3"
fetch_package game "$4" "$5"
python3 - "$revision" <<'PY'
import json, sys
from pathlib import Path
rev = sys.argv[1]
manifest = json.loads(Path("launcher/DEV-MANIFEST.json").read_text())
if (manifest["revision"], manifest["platform"], manifest["kind"]) != (rev, "linux-x86_64", "ozlauncher-dev"):
    sys.exit("Launcher incompatível")
if Path("game/DEV-REVISION.txt").read_text().strip() != rev or Path("game/DEV-MODE.txt").read_bytes() != f"shelter-dev\n{rev}\n".encode():
    sys.exit("Shelter incompatível")
PY
chmod 700 launcher/OzLauncher game/OzGame
if [[ -z ${XAUTHORITY:-} && -f "$HOME/.Xauthority" ]]; then export XAUTHORITY="$HOME/.Xauthority"; fi
export HOME="$root/home" XDG_DATA_HOME="$root/data" XDG_CONFIG_HOME="$root/config" XDG_CACHE_HOME="$root/cache" XDG_STATE_HOME="$root/state"
mkdir "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
app="$XDG_DATA_HOME/com.outbreakzones.ozlauncher"
slot="$app/versions/shelter-dev"
src="$app/repair-source/versions/shelter-dev"
mkdir -p "$slot" "$src"
cp -a game/. "$slot/"
cp -a game/. "$src/"
printf 'R5 damaged copy' > "$slot/OzGame.pck"
printf 'SHA-256 do manifesto para colar no Launcher\n'
sha256sum game/SHA256SUMS.txt | cut -d' ' -f1
echo "Shelter DEV → Verificar arquivos (deve falhar no PCK) → Reparar → Verificar → Iniciar → F5/F9. Feche o jogo e o Launcher."
./launcher/OzLauncher
(cd "$slot" && sha256sum --strict -c SHA256SUMS.txt)
for file in game/*; do
    cmp "$file" "$src/${file##*/}"
    cmp "$file" "$slot/${file##*/}"
done
[[ ! -e "$app/versions/.shelter-repair" ]]
shopt -s nullglob
history=("$app"/versions/shelter-history-*/previous/OzGame.pck)
[[ ${#history[@]} == 1 ]]
printf 'R5 damaged copy' | cmp - "${history[0]}"
echo OZ_H07B_R5_FILES_PASS
