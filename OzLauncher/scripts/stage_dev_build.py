"""Stage the current build without invoking the executable."""
import hashlib
import os
from pathlib import Path
import shutil

root = Path(__file__).resolve().parents[1]
source = root / "src-tauri" / "target" / "release" / ("ozlauncher.exe" if os.name == "nt" else "ozlauncher")
dest = root / "dev-build"
dest.mkdir(exist_ok=False)
binary = dest / ("OzLauncher.exe" if os.name == "nt" else "OzLauncher")
shutil.copy2(source, binary)
for filename in ("package-lock.json", "src-tauri/Cargo.lock"):
    shutil.copy2(root / filename, dest / Path(filename).name)
files = sorted(dest.iterdir())
with (dest / "SHA256SUMS.txt").open("w", encoding="utf-8", newline="\n") as output:
    for path in files:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        output.write(f"{digest.hexdigest()}  {path.name}\n")
(dest / "LEIA-ME.txt").write_text(
    "OzLauncher Foundation — build de desenvolvimento, não homologada.\n"
    "Requer bibliotecas de runtime nativas (WebKitGTK 4.1 no Linux, WebView2 no Windows).\n"
    "Confira SHA256SUMS.txt antes de executar. Hash não é assinatura de release.\n"
    "OzGame não acompanha este pacote. Nenhum instalador ou atualização automática.\n"
    "Validação gráfica e integração com jogo exportado ainda pendentes.\n",
    encoding="utf-8",
)
