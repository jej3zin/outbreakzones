import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import tarfile
import zipfile
import sys

import package_release as package

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("dev_manifest", ROOT / "OzLauncher/scripts/dev_manifest.py")
manifest = importlib.util.module_from_spec(spec)
spec.loader.exec_module(manifest)
REV = "a" * 40

class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.inputs = self.root / "inputs"
        self.out = self.root / "out"
        for platform in ("linux", "windows"):
            suffix = ".exe" if platform == "windows" else ""
            game = self.inputs / f"OzGame-{platform}"
            game.mkdir(parents=True)
            names = ("OzGame" + suffix, "OzGame.pck")
            for name in names:
                (game / name).write_bytes(b"fixture")
            (game / "LEIA-ME.txt").write_text("fixture")
            (game / "SHA256SUMS.txt").write_text("".join(f"{package.digest(game / name)}  {name}\n" for name in names))
            launcher = self.inputs / f"OzLauncher-{platform}"
            launcher.mkdir()
            for name in ("OzLauncher" + suffix, "LEIA-ME.txt", "Cargo.lock", "package-lock.json"):
                (launcher / name).write_bytes(b"fixture")
            manifest.make_manifest(launcher, platform + "-x86_64", REV)

    def world_inputs(self):
        for platform in ("linux", "windows"):
            folder = self.inputs / f"OzGame-{platform}"
            exe = "OzGame.exe" if platform == "windows" else "OzGame"
            (folder / "DEV-REVISION.txt").write_text(REV + "\n", encoding="ascii")
            names = sorted([exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt"])
            (folder / "SHA256SUMS.txt").write_text("".join(f"{package.digest(folder / name)}  {name}\n" for name in names), encoding="ascii")

    def run_pack(self, revision=REV, world=False, outbreak=False, survival=False):
        with patch.object(sys, "argv", ["package_release", str(self.inputs), str(self.out), revision] + (["--world"] if world else []) + (["--outbreak"] if outbreak else []) + (["--survival"] if survival else [])):
            package.main()

    def test_four_archives_and_checksums(self):
        self.run_pack()
        self.assertEqual(len(list(self.out.iterdir())), 5)
        for line in (self.out / "SHA256SUMS.txt").read_text().splitlines():
            digest, name = line.split("  ", 1)
            self.assertEqual(package.digest(self.out / name), digest)
        with tarfile.open(self.out / "OzGame-linux-x86_64.tar.gz") as archive:
            self.assertEqual(archive.getmember("OzGame").mode, 0o755)
            self.assertIn("OzGame.pck", archive.getnames())
            self.assertEqual(archive.extractfile("REVISION.txt").read().decode().strip(), REV)
        with zipfile.ZipFile(self.out / "OzLauncher-windows-x86_64.zip") as archive:
            self.assertIsNone(archive.testzip())
            self.assertIn("OzLauncher.exe", archive.namelist())

    def test_world_archives_preserve_exact_inner_manifest(self):
        self.world_inputs()
        self.run_pack(world=True)
        for platform, suffix in (("linux", ".tar.gz"), ("windows", ".zip")):
            folder = self.inputs / f"OzGame-{platform}"
            archive = self.out / f"OzGame-{platform}-x86_64{suffix}"
            if platform == "linux":
                with tarfile.open(archive) as opened:
                    for name in ("SHA256SUMS.txt", "DEV-REVISION.txt", "LEIA-ME.txt", "OzGame", "OzGame.pck"):
                        self.assertEqual(opened.extractfile(name).read(), (folder / name).read_bytes())
                    self.assertIn("INSTALL.txt", opened.getnames())
            else:
                with zipfile.ZipFile(archive) as opened:
                    for name in ("SHA256SUMS.txt", "DEV-REVISION.txt", "LEIA-ME.txt", "OzGame.exe", "OzGame.pck"):
                        self.assertEqual(opened.read(name), (folder / name).read_bytes())
                    self.assertIn("INSTALL.txt", opened.namelist())
        self.assertEqual(len(list(self.out.iterdir())), 5)

    def test_outbreak_archives_preserve_manifest_and_modes(self):
        self.world_inputs()
        self.run_pack(outbreak=True)
        for platform, suffix in (("linux", ".tar.gz"), ("windows", ".zip")):
            folder = self.inputs / f"OzGame-{platform}"
            path = self.out / f"OzGame-{platform}-x86_64{suffix}"
            exe = "OzGame.exe" if platform == "windows" else "OzGame"
            if platform == "linux":
                with tarfile.open(path) as archive:
                    for name in (exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt", "SHA256SUMS.txt"):
                        self.assertEqual(archive.extractfile(name).read(), (folder / name).read_bytes())
                    self.assertEqual(archive.getmember(exe).mode, 0o755)
                    instructions = archive.extractfile("INSTALL.txt").read().decode()
            else:
                with zipfile.ZipFile(path) as archive:
                    self.assertIsNone(archive.testzip())
                    for name in (exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt", "SHA256SUMS.txt"):
                        self.assertEqual(archive.read(name), (folder / name).read_bytes())
                    instructions = archive.read("INSTALL.txt").decode()
            self.assertNotIn("\\n", instructions)
            for marker in ("versions/outbreak-dev", "-- --oz-outbreak", "-- --oz-world", "experimental"):
                self.assertIn(marker, instructions)
        self.assertEqual(len(list(self.out.iterdir())), 5)
        for line in (self.out / "SHA256SUMS.txt").read_text().splitlines():
            digest, name = line.split("  ", 1)
            self.assertEqual(package.digest(self.out / name), digest)

    def test_survival_archives_preserve_manifest_and_modes(self):
        self.world_inputs()
        self.run_pack(survival=True)
        for platform, extension in (("linux", ".tar.gz"), ("windows", ".zip")):
            folder = self.inputs / f"OzGame-{platform}"
            path = self.out / f"OzGame-{platform}-x86_64{extension}"
            exe = "OzGame.exe" if platform == "windows" else "OzGame"
            names = (exe, "OzGame.pck", "DEV-REVISION.txt", "LEIA-ME.txt", "SHA256SUMS.txt")
            if platform == "linux":
                with tarfile.open(path) as archive:
                    for name in names:
                        self.assertEqual(archive.extractfile(name).read(), (folder / name).read_bytes())
                    self.assertEqual(archive.getmember(exe).mode, 0o755)
                    instructions = archive.extractfile("INSTALL.txt").read().decode()
            else:
                with zipfile.ZipFile(path) as archive:
                    self.assertIsNone(archive.testzip())
                    for name in names:
                        self.assertEqual(archive.read(name), (folder / name).read_bytes())
                    instructions = archive.read("INSTALL.txt").decode()
            for marker in ("Survival 0.4.0", "versions/survival-dev", "-- --oz-outbreak --oz-survival",
                           "-- --oz-world", "--disable-vsync --max-fps 60", "experimental", "VSync remains enabled"):
                self.assertIn(marker, instructions)
        self.assertEqual(len(list(self.out.iterdir())), 5)
        for line in (self.out / "SHA256SUMS.txt").read_text().splitlines():
            digest, name = line.split("  ", 1)
            self.assertEqual(package.digest(self.out / name), digest)

    def test_survival_wrong_revision_rejected(self):
        self.world_inputs()
        with self.assertRaises(ValueError):
            self.run_pack("b" * 40, survival=True)

    def test_survival_tampered_game_rejected(self):
        self.world_inputs()
        (self.inputs / "OzGame-linux/OzGame.pck").write_bytes(b"tampered")
        with self.assertRaises(ValueError):
            self.run_pack(survival=True)

    def test_survival_incompatible_modes_rejected(self):
        with self.assertRaises(SystemExit):
            self.run_pack(outbreak=True, survival=True)

    def test_outbreak_wrong_revision_rejected(self):
        self.world_inputs()
        with self.assertRaises(ValueError):
            self.run_pack("b" * 40, outbreak=True)

    def test_outbreak_tampered_readme_rejected(self):
        self.world_inputs()
        (self.inputs / "OzGame-linux/LEIA-ME.txt").write_text("tampered")
        with self.assertRaises(ValueError):
            self.run_pack(outbreak=True)

    def test_outbreak_incomplete_manifest_rejected(self):
        self.world_inputs()
        path = self.inputs / "OzGame-linux/SHA256SUMS.txt"
        path.write_text(path.read_text().splitlines()[0] + "\n")
        with self.assertRaises(ValueError):
            self.run_pack(outbreak=True)

    def test_outbreak_extra_file_rejected(self):
        self.world_inputs()
        (self.inputs / "OzGame-linux/unexpected.txt").write_text("extra")
        with self.assertRaises(ValueError):
            self.run_pack(outbreak=True)

    def test_incompatible_package_modes_rejected(self):
        with self.assertRaises(SystemExit):
            self.run_pack(world=True, outbreak=True)

    def test_world_wrong_revision_rejected(self):
        self.world_inputs()
        with self.assertRaises(ValueError):
            self.run_pack("b" * 40, world=True)

    def test_world_tampered_readme_rejected(self):
        self.world_inputs()
        (self.inputs / "OzGame-linux/LEIA-ME.txt").write_text("tampered")
        with self.assertRaises(ValueError):
            self.run_pack(world=True)

    def test_world_incomplete_manifest_rejected(self):
        self.world_inputs()
        path = self.inputs / "OzGame-linux/SHA256SUMS.txt"
        path.write_text(path.read_text().splitlines()[0] + "\n")
        with self.assertRaises(ValueError):
            self.run_pack(world=True)

    def test_tampered_game_rejected(self):
        (self.inputs / "OzGame-linux/OzGame.pck").write_bytes(b"tampered")
        with self.assertRaises(ValueError):
            self.run_pack()

    def test_missing_game_rejected(self):
        (self.inputs / "OzGame-linux/OzGame.pck").unlink()
        with self.assertRaises(ValueError):
            self.run_pack()

    def test_tampered_launcher_rejected(self):
        (self.inputs / "OzLauncher-linux/OzLauncher").write_bytes(b"tampered")
        with self.assertRaises(ValueError):
            self.run_pack()

    def test_wrong_revision_rejected(self):
        with self.assertRaises(ValueError):
            self.run_pack("b" * 40)

    def test_invalid_revision_rejected(self):
        with self.assertRaises(ValueError):
            self.run_pack("invalid")

if __name__ == "__main__":
    unittest.main()
