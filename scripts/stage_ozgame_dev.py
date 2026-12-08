"""Create manifests for development exports; never execute or install files."""
import hashlib
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "dev-build"
for platform, executable in (("linux", "OzGame"), ("windows", "OzGame.exe")):
    directory = root / platform
    entries = []
    for name in (executable, "OzGame.pck"):
        path = directory / name
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError(f"Missing export: {platform}/{name}")
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        entries.append(f"{digest.hexdigest()}  {name}")
    (directory / "SHA256SUMS.txt").write_text("\n".join(entries) + "\n", encoding="utf-8", newline="\n")
    (directory / "LEIA-ME.txt").write_text(
        "OzGame Foundation - build DEV nao homologado.\n"
        "Manter o executavel e OzGame.pck juntos. Verificar SHA256SUMS.txt.\n"
        "Copiar apenas para a pasta de desenvolvimento exibida por OzLauncher.\n"
        "Linux: chmod +x OzGame. Nao substituir uma instalacao existente sem backup.\n"
        "WASD: mover; Shift: correr; Ctrl: agachar; roda: zoom.\n"
        "Arte provisoria, sem saves, instalador ou atualizador.\n"
        "Linux: smoke headless; Windows: exportacao cruzada, execucao ainda nao validada.\n"
        "Checksums nao equivalem a assinatura de release.\n",
        encoding="utf-8",
    )
