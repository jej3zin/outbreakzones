"""Stage the current native build, then verify the complete developer package."""
import os
from pathlib import Path
import shutil
from dev_manifest import make_manifest, verify

root = Path(__file__).resolve().parents[1]
source = root / "src-tauri" / "target" / "release" / ("ozlauncher.exe" if os.name == "nt" else "ozlauncher")
dest = root / "dev-build"
dest.mkdir(exist_ok=False)
binary = dest / ("OzLauncher.exe" if os.name == "nt" else "OzLauncher")
shutil.copy2(source, binary)
for filename in ("package-lock.json", "src-tauri/Cargo.lock"):
    shutil.copy2(root / filename, dest / Path(filename).name)
(dest / "LEIA-ME.txt").write_text(
    "OzLauncher Foundation / World / Outbreak / Survival — build de desenvolvimento, não homologada.\n"
    "Requer bibliotecas nativas (WebKitGTK 4.1 no Linux, WebView2 no Windows).\n"
    "Confira SHA256SUMS.txt antes de executar. Hash não é assinatura de release.\n"
    "OzGame não acompanha este pacote. Nenhum instalador ou atualização automática.\n"
    "Validação gráfica e integração desta revisão ainda pendentes.\n", encoding="utf-8")
platform = "windows-x86_64" if os.name == "nt" else "linux-x86_64"
revision = os.environ["GITHUB_SHA"]
make_manifest(dest, platform, revision)
verify(dest, platform, revision)
print("OZ_DEV_MANIFEST_PASS", platform, revision)
