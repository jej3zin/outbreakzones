"""Verify native export from the current workflow artifact, without running it."""
import hashlib
import os
from pathlib import Path
import sys

root = Path(sys.argv[1]).resolve()
exe = "OzGame.exe" if os.name == "nt" else "OzGame"
matches = list(root.rglob("SHA256SUMS.txt"))
if len(matches) != 1:
    raise SystemExit("Missing or ambiguous checksum list")
folder = matches[0].parent
expected = {exe, "OzGame.pck"}
if {p.name for p in folder.iterdir()} != expected | {"SHA256SUMS.txt", "LEIA-ME.txt"}:
    raise SystemExit("Unexpected export contents")
seen = set()
for line in matches[0].read_text(encoding="utf-8").splitlines():
    digest, name = line.split("  ", 1)
    if name not in expected or name in seen:
        raise SystemExit("Invalid or duplicate filename")
    target = folder / name
    if target.is_symlink() or not target.is_file() or target.stat().st_size == 0:
        raise SystemExit("Invalid export file")
    with target.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest()
    if actual != digest:
        raise SystemExit("Export digest mismatch")
    seen.add(name)
if seen != expected:
    raise SystemExit("Incomplete checksum list")
with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as stream:
    stream.write(f"OZ_TEST_GAME_DIR={folder}\n")
print("OZ_REAL_EXPORT_VERIFIED")
