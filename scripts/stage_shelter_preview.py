"""Stage/verify an unsigned, mode-bound Shelter DEV preview without installing it."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil

REVISION = re.compile(r"[0-9a-f]{40}")
EXECUTABLES = {"linux": "OzGame", "windows": "OzGame.exe"}
METADATA = {"DEV-REVISION.txt", "DEV-MODE.txt", "LEIA-ME.txt"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def require_revision(revision):
    require(REVISION.fullmatch(revision) is not None, "Exact build revision required")


def require_regular(path):
    require(not path.is_symlink() and path.is_file() and path.stat().st_size > 0,
            f"Invalid payload: {path.name}")


def inventory(folder, names):
    require(not folder.is_symlink() and folder.is_dir(), "Invalid preview directory")
    require({p.name for p in folder.iterdir()} == names, "Unexpected preview contents")
    for name in names:
        require_regular(folder / name)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def manifest(folder, names):
    return "".join(f"{digest(folder / name)}  {name}\n" for name in sorted(names))


def read_small(path, limit):
    with path.open("rb") as stream:
        raw = stream.read(limit + 1)
    require(len(raw) <= limit, f"Metadata exceeds limit: {path.name}")
    return raw


def verify(folder, target, revision):
    require_revision(revision)
    names = {EXECUTABLES[target], "OzGame.pck"} | METADATA
    inventory(folder, names | {"SHA256SUMS.txt"})
    require(read_small(folder / "DEV-REVISION.txt", 128) == (revision + "\n").encode(),
            "Preview revision mismatch")
    require(read_small(folder / "DEV-MODE.txt", 128) == f"shelter-dev\n{revision}\n".encode(),
            "Shelter mode or revision mismatch")
    require(read_small(folder / "SHA256SUMS.txt", 4096) == manifest(folder, names).encode(),
            "Preview checksum or inventory mismatch")


def stage(source, destination, target, revision):
    require_revision(revision)
    executable = EXECUTABLES[target]
    payload = {executable, "OzGame.pck"}
    inventory(source, payload)
    # A new separate artifact only; never overwrite an existing directory.
    require(not destination.exists() and not destination.is_symlink(), "Destination already exists")
    require(source.resolve() not in destination.resolve().parents, "Destination inside source")
    destination.mkdir(parents=True, exist_ok=False)
    for name in payload:
        shutil.copy2(source / name, destination / name)
    (destination / "DEV-REVISION.txt").write_bytes((revision + "\n").encode())
    (destination / "DEV-MODE.txt").write_bytes(f"shelter-dev\n{revision}\n".encode())
    command = "./OzGame" if target == "linux" else ".\\OzGame.exe"
    prep = "sha256sum -c SHA256SUMS.txt && chmod +x OzGame\n" if target == "linux" else "Verifique SHA256SUMS.txt com ferramenta SHA-256 confiavel.\n"
    (destination / "LEIA-ME.txt").write_text(
        "Outbreak Zones Shelter 0.5.0 DEV - candidata; nao implica publicacao.\n"
        "Extraia em pasta separada e confira a revisao exata do run.\n"
        + prep + f"Executar: {command} -- --oz-outbreak --oz-shelter\n"
        + (f"Alternativa Linux/NVIDIA: {command} --fullscreen --resolution 1920x1080 --disable-vsync --max-fps 60 -- --oz-outbreak --oz-shelter\n" if target == "linux" else "")
        + "OzLauncher: copie os seis arquivos verificados para versions/shelter-dev; preserve os quatro slots anteriores.\n"
        + "Save independente user://shelter-play/v1 (schemas 16-28, conforme o estado). F5 salva, F9 restaura. Nao misture saves de outros modos.\n"
        + "Nao abra duas instancias no mesmo perfil. Sem instalador ou download automatico. Reparo local via Launcher exige referencia verificada.\n"
        + "Checksums e identidade DEV detectam inconsistencias; nao autenticam o publicador.\n",
        encoding="utf-8", newline="\n",
    )
    (destination / "SHA256SUMS.txt").write_text(
        manifest(destination, payload | METADATA), encoding="utf-8", newline="\n"
    )
    verify(destination, target, revision)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("stage", "verify"):
        command = commands.add_parser(name)
        command.add_argument("target", choices=EXECUTABLES)
        command.add_argument("revision")
        command.add_argument("folder", type=Path)
        if name == "stage":
            command.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.command == "stage":
        stage(args.folder, args.destination, args.target, args.revision)
    else:
        verify(args.folder, args.target, args.revision)
    print(f"OZ_SHELTER_PREVIEW_{args.command.upper()}_PASS {args.target} {args.revision}")
