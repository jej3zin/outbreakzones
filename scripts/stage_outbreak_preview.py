"""Stage separate, unsigned Outbreak DEV previews; never install or run payloads."""
import hashlib
import os
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1] / "dev-build"
revision = os.environ.get("GITHUB_SHA", "")
if not re.fullmatch(r"[0-9a-f]{40}", revision):
    raise RuntimeError("Exact build revision required")
for target, executable in (("linux", "OzGame"), ("windows", "OzGame.exe")):
    folder = root / target
    expected = {executable, "OzGame.pck"}
    if {p.name for p in folder.iterdir()} != expected:
        raise RuntimeError(f"Unexpected export contents: {target}")
    for name in expected:
        path = folder / name
        if path.is_symlink() or not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError(f"Invalid payload: {target}/{name}")
    (folder / "DEV-REVISION.txt").write_text(revision + "\n", encoding="utf-8", newline="\n")
    command = "./OzGame" if target == "linux" else ".\\OzGame.exe"
    prep = "sha256sum -c SHA256SUMS.txt && chmod +x OzGame\n" if target == "linux" else "Verifique SHA256SUMS.txt com ferramenta SHA-256 confiavel.\n"
    (folder / "LEIA-ME.txt").write_text(
        "Outbreak Zones 0.5.0 DEV - modos Foundation, World, Outbreak e Survival; a assinatura de distribuicao, se houver, cobre o inventario externo.\n"
        "Extraia em pasta separada; mantenha cada slot independente.\n"
        + prep
        + f"Outbreak: {command} -- --oz-outbreak\n"
        + f"Survival DEV: {command} -- --oz-outbreak --oz-survival\n"
        + (f"Alternativa Linux/NVIDIA se houver quedas com VSync: {command} --fullscreen --resolution 1920x1080 --disable-vsync --max-fps 60 -- --oz-outbreak --oz-survival\n" if target == "linux" else "")
        + "Survival: G coletar, 1 comer, 2 beber, 3 bandagem, H dormir/acordar em abrigo; F5/F9 perfil separado.\n"
        + f"Benchmark FHD: {command} --resolution 1920x1080 --max-fps 60 -- --oz-outbreak --oz-outbreak-perf\n"
        + "WASD mover, Shift correr, Ctrl agachar, roda zoom, E na escada, mouse esquerdo atacar alvo, mouse direito ataque direcional, Espaco esquiva.\n"
        + "Executavel e OzGame.pck devem ficar juntos. Arte provisoria; saves DEV isolados. F5 salva, F9 recupera.\n"
        + "OzLauncher: copie os cinco arquivos verificados para versions/survival-dev para Survival; versions/outbreak-dev permanece independente. Nao substitua Foundation, World ou Outbreak.\n"
        + "Nao abra duas instancias Outbreak com o mesmo perfil user://outbreak-play/v1.\n"
        + "Se outbreak-writer.pending persistir apos falha, feche TODAS as instancias, faca backup do perfil e revise a pasta de bloqueio vazia antes de remove-la manualmente. Nunca remova durante execucao.\n"
        + "Checksums detectam alteracoes, nao autenticam o publicador.\n",
        encoding="utf-8", newline="\n",
    )
    lines = []
    for name in sorted(expected | {"DEV-REVISION.txt", "LEIA-ME.txt"}):
        with (folder / name).open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        lines.append(f"{digest}  {name}")
    (folder / "SHA256SUMS.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
