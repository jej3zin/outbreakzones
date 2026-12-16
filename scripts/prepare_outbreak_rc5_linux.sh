#!/usr/bin/env bash
# Prepare only: isolated verified DEV files; no installation or execution.
set -Eeuo pipefail
umask 077
REPO=jej3zin/outbreakzones
REV=d3e62b2c3f48ca51efeff23059f284d1a2b22ccd
GAME_RUN=49792534070
LAUNCHER_RUN=49792533956
for cmd in gh python3 sha256sum; do command -v "$cmd" >/dev/null || { echo "Falta: $cmd" >&2; exit 1; }; done
gh auth status --hostname github.com
ROOT="$(mktemp -d "$HOME/OZ-Outbreak-RC5-XXXXXXXX")"
echo "ROOT=$ROOT"
mkdir -p "$ROOT/game" "$ROOT/launcher" "$ROOT/profile/data" "$ROOT/profile/config" "$ROOT/profile/cache"
gh run download "$GAME_RUN" -R "$REPO" -n "OzGame-OUTBREAK-DEV-linux-x86_64-$REV" -D "$ROOT/game"
gh run download "$LAUNCHER_RUN" -R "$REPO" -n "OzLauncher-DEV-ubuntu-24.04-$REV" -D "$ROOT/launcher"
python3 - "$ROOT" "$REV" <<'PY'
import hashlib
import json
import re
import stat
import sys
from pathlib import Path

root = Path(sys.argv[1])
rev = sys.argv[2]
def require(ok, message):
    if not ok:
        raise SystemExit(message)
def inventory(folder, names):
    require({p.name for p in folder.iterdir()} == names, f"Inventario invalido: {folder}")
    for name in names:
        info = (folder/name).lstat()
        require(stat.S_ISREG(info.st_mode) and info.st_size > 0, f"Arquivo invalido: {name}")
def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()
def sums(folder, names):
    path = folder/"SHA256SUMS.txt"
    require(path.stat().st_size <= 65536, "Manifesto grande demais")
    seen = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", line)
        require(match is not None, "Linha SHA256 invalida")
        value, name = match.groups()
        require(name in names and name not in seen, "Nome ausente, extra ou duplicado")
        require(digest(folder/name) == value, f"Hash invalido: {name}")
        seen.add(name)
    require(seen == names, "Inventario SHA256 incompleto")
game = root/"game"
game_files = {"OzGame","OzGame.pck","DEV-REVISION.txt","LEIA-ME.txt"}
inventory(game, game_files|{"SHA256SUMS.txt"})
sums(game, game_files)
require((game/"DEV-REVISION.txt").read_text().strip()==rev, "Revisao do jogo diverge")
launcher = root/"launcher"
files = {"OzLauncher","Cargo.lock","package-lock.json","LEIA-ME.txt"}
inventory(launcher,files|{"DEV-MANIFEST.json","SHA256SUMS.txt"})
sums(launcher,files|{"DEV-MANIFEST.json"})
manifest_path = launcher/"DEV-MANIFEST.json"
require(manifest_path.stat().st_size <= 65536, "Manifesto grande demais")
manifest = json.loads(manifest_path.read_text())
require(set(manifest)=={"schema","kind","platform","revision","files"} and type(manifest["schema"]) is int and manifest["schema"]==1 and manifest["kind"]=="ozlauncher-dev" and manifest["platform"]=="linux-x86_64" and manifest["revision"]==rev,"Manifesto launcher invalido")
seen=set()
for entry in manifest["files"]:
    require(set(entry)=={"name","size","sha256"},"Registro invalido")
    name=entry["name"]
    require(name in files and name not in seen,"Nome invalido")
    require(type(entry["size"]) is int and entry["size"]==(launcher/name).stat().st_size and entry["sha256"]==digest(launcher/name),"Registro diverge")
    seen.add(name)
require(seen==files,"Manifesto incompleto")
print("OZ_RC5_ARTIFACTS_PASS",rev)
PY
chmod u+x "$ROOT/game/OzGame" "$ROOT/launcher/OzLauncher"
SLOT="$ROOT/profile/data/com.outbreakzones.ozlauncher/versions"
for mode in foundation world-dev outbreak-dev; do
  mkdir -p "$SLOT/$mode"
  cp -a "$ROOT/game/." "$SLOT/$mode/"
done
cat > "$ROOT/run-launcher.sh" <<'BASH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
export XDG_DATA_HOME="$ROOT/profile/data"
export XDG_CONFIG_HOME="$ROOT/profile/config"
export XDG_CACHE_HOME="$ROOT/profile/cache"
export __NV_PRIME_RENDER_OFFLOAD=1
export __GLX_VENDOR_LIBRARY_NAME=nvidia
exec "$ROOT/launcher/OzLauncher"
BASH
cat > "$ROOT/run-benchmark.sh" <<'BASH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
export XDG_DATA_HOME="$ROOT/benchmark-profile/data"
export XDG_CONFIG_HOME="$ROOT/benchmark-profile/config"
export XDG_CACHE_HOME="$ROOT/benchmark-profile/cache"
export __NV_PRIME_RENDER_OFFLOAD=1
export __GLX_VENDOR_LIBRARY_NAME=nvidia
LOG="$(mktemp "$ROOT/benchmark-XXXXXXXX.log")"
"$ROOT/game/OzGame" --fullscreen --resolution 1920x1080 --max-fps 60 -- --oz-outbreak --oz-outbreak-perf 2>&1 | tee "$LOG"
grep -Fx 'OZ_OUTBREAK_READY' "$LOG"
grep '^OZ_OUTBREAK_GRAPHICS_LOAD ' "$LOG"
grep '^OZ_GRAPHICS_BASELINE ' "$LOG"
if grep -E 'SCRIPT ERROR:|^ERROR:' "$LOG"; then exit 1; fi
echo "LOG=$LOG"
BASH
chmod u+x "$ROOT/run-launcher.sh" "$ROOT/run-benchmark.sh"
echo "OZ_RC5_PREPARED $ROOT"
printf 'Launcher: %q\nBenchmark (feche o launcher antes): %q\n' "$ROOT/run-launcher.sh" "$ROOT/run-benchmark.sh"
