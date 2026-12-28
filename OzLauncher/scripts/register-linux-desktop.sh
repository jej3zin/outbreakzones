#!/usr/bin/env bash
# Register an already built OzLauncher executable for the current Linux user.
set -euo pipefail
umask 077
[[ "$(uname -s)" == Linux ]] || { echo "Somente Linux." >&2; exit 1; }
[[ $# == 1 ]] || { echo "Uso: $0 /caminho/para/ozlauncher" >&2; exit 2; }
binary="$(realpath -- "$1")"
[[ -f "$binary" && -x "$binary" ]] || { echo "Executável não encontrado ou sem permissão." >&2; exit 1; }
# Desktop Exec is not a shell; reject special syntax rather than interpolating it.
case "$binary" in *$'\n'*|*$'\r'*|*'"'*|*'\'*|*'$'*|*'%'*|*'`'*) echo "Caminho contém caracteres não suportados pelo registro." >&2; exit 1;; esac
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
icon="$script_dir/../src-tauri/icons/icon.png"
expected=a59067aa14d0f031d25b9370ebd50b97e82c40ecfce8d2d47226f1ad1c9fb92f
[[ "$(sha256sum -- "$icon" | cut -d ' ' -f1)" == "$expected" ]] || { echo "Ícone oficial inválido." >&2; exit 1; }
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
[[ "$data_home" == /* ]] || { echo "XDG_DATA_HOME precisa ser absoluto." >&2; exit 1; }
id=com.outbreakzones.ozlauncher
apps="$data_home/applications"
icons="$data_home/icons/hicolor/64x64/apps"
desktop="$apps/$id.desktop"
dest_icon="$icons/$id.png"
mkdir -p -- "$apps" "$icons"
[[ ! -L "$desktop" && ! -L "$dest_icon" ]] || { echo "Recusado: destino é link simbólico." >&2; exit 1; }
if [[ -e "$desktop" ]] && ! grep -qx 'X-OzLauncher-Managed=true' "$desktop"; then
  echo "Entrada existente não gerenciada; não foi sobrescrita: $desktop" >&2; exit 1
fi
if [[ -e "$dest_icon" ]] && ! cmp -s -- "$icon" "$dest_icon"; then
  echo "Ícone existente diferente; não foi sobrescrito: $dest_icon" >&2; exit 1
fi
temp="$(mktemp "$apps/.ozlauncher.XXXXXXXX.desktop")"
trap 'rm -f -- "$temp"' EXIT
cat > "$temp" <<DESKTOP
[Desktop Entry]
Type=Application
Name=OzLauncher
Comment=Outbreak Zones
Exec="$binary"
Icon=$id
Terminal=false
Categories=Game;
StartupWMClass=ozlauncher
X-OzLauncher-Managed=true
DESKTOP
if command -v desktop-file-validate >/dev/null; then desktop-file-validate "$temp"; fi
install -m 644 -- "$icon" "$dest_icon"
chmod 644 "$temp"
mv -f -- "$temp" "$desktop"
if command -v update-desktop-database >/dev/null; then update-desktop-database "$apps" || true; fi
echo "OzLauncher registrado: $desktop"
echo "Abra OzLauncher pelo menu de aplicativos. Para desfazer, remova a entrada e o PNG registrados."
