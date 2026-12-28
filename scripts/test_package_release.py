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
import accept_shelter_rc_linux as accept
from stage_shelter_preview import stage, verify, manifest as shelter_manifest, METADATA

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

    def run_pack(self, revision=REV, world=False, outbreak=False, survival=False, shelter=False, notice_dir=None):
        with patch.object(sys, "argv", ["package_release", str(self.inputs), str(self.out), revision] + (["--world"] if world else []) + (["--outbreak"] if outbreak else []) + (["--survival"] if survival else []) + (["--shelter"] if shelter else []) + (["--notice-dir", str(notice_dir)] if notice_dir else [])):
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

    def shelter_inputs(self):
        self.world_inputs()
        for platform in ("linux", "windows"):
            folder = self.inputs / f"OzGame-{platform}"
            other = self.inputs / f"OzGame-other-{platform}"
            folder.rename(other)
            payload = self.root / f"export-{platform}"
            payload.mkdir()
            exe = "OzGame.exe" if platform == "windows" else "OzGame"
            for name in (exe, "OzGame.pck"):
                (payload / name).write_bytes((other / name).read_bytes())
            stage(payload, folder, platform, REV)

    def test_shelter_archives_keep_two_verified_inventories_and_launcher(self):
        self.shelter_inputs()
        self.run_pack(shelter=True)
        for platform, extension in (("linux", ".tar.gz"), ("windows", ".zip")):
            exe = "OzGame.exe" if platform == "windows" else "OzGame"
            for app in ("OzGame", "OzLauncher"):
                path = self.out / f"{app}-{platform}-x86_64{extension}"
                extracted = self.root / f"check-{app}-{platform}"
                extracted.mkdir()
                with (tarfile.open(path) if platform == "linux" else zipfile.ZipFile(path)) as archive:
                    names = archive.getnames() if platform == "linux" else archive.namelist()
                    self.assertEqual(len(names), len(set(names)))
                    for name in names:
                        # Exact known generated inventory; disallow unsafe names in test extraction.
                        self.assertFalse(Path(name).is_absolute())
                        self.assertNotIn("..", Path(name).parts)
                        target = extracted / name
                        target.parent.mkdir(parents=True, exist_ok=True)
                        target.write_bytes(archive.extractfile(name).read() if platform == "linux" else archive.read(name))
                    if platform == "linux":
                        self.assertEqual(archive.getmember("shelter/OzGame" if app == "OzGame" else "OzLauncher").mode, 0o755)
                        if app == "OzGame":
                            self.assertEqual(archive.getmember("other-modes/OzGame").mode, 0o755)
                    else:
                        self.assertIsNone(archive.testzip())
                instructions = (extracted / "INSTALL.txt").read_text()
                for marker in ("Shelter 0.5.0", "versions/shelter-dev", "other-modes/",
                               "-- --oz-outbreak --oz-shelter", "schema 28", "experimental"):
                    self.assertIn(marker, instructions)
                self.assertEqual((extracted / "REVISION.txt").read_text().strip(), REV)
                if app == "OzGame":
                    verify(extracted / "shelter", platform, REV)
                    package.verify_world(extracted / "other-modes", exe, REV)
                    for prefix, source in (("shelter", f"OzGame-{platform}"), ("other-modes", f"OzGame-other-{platform}")):
                        for original in (self.inputs / source).iterdir():
                            self.assertEqual((extracted / prefix / original.name).read_bytes(), original.read_bytes())
                else:
                    for original in (self.inputs / f"OzLauncher-{platform}").iterdir():
                        self.assertEqual((extracted / original.name).read_bytes(), original.read_bytes())
                    # Verify the unchanged exact launcher inventory in isolation.
                    for extra in ("INSTALL.txt", "LICENSE", "REVISION.txt"):
                        (extracted / extra).unlink()
                    manifest.verify(extracted, platform + "-x86_64", REV)
        self.assertEqual(len(list(self.out.iterdir())), 5)
        for line in (self.out / "SHA256SUMS.txt").read_text().splitlines():
            sha, name = line.split("  ", 1)
            self.assertEqual(package.digest(self.out / name), sha)

    def test_standalone_notice_archives_and_acceptance(self):
        self.shelter_inputs()
        evidence = self.root / "notices"
        evidence.mkdir()
        for name in package.NOTICE_BY_PLATFORM.values():
            with zipfile.ZipFile(evidence / name, "w") as z:
                for item in ("rust/packages.json", "npm-godot/report.json",
                             "npm-godot/Godot-LICENSE.txt", "npm-godot/Godot-COPYRIGHT.txt"):
                    z.writestr(item, "fixture")
        with zipfile.ZipFile(evidence / package.MPL_SOURCE, "w") as z:
            z.writestr("SOURCE-INDEX.json", "fixture")
            z.writestr("selectors-0.41.0.crate", "fixture")
        self.run_pack(shelter=True, notice_dir=evidence)
        for platform, extension in (("linux", ".tar.gz"), ("windows", ".zip")):
            for app in ("OzGame", "OzLauncher"):
                p = self.out / f"{app}-{platform}-x86_64{extension}"
                with (tarfile.open(p) if platform == "linux" else zipfile.ZipFile(p)) as z:
                    read = (lambda n: z.extractfile(n).read()) if platform == "linux" else z.read
                    for name in (package.NOTICE_BY_PLATFORM[platform], package.MPL_SOURCE):
                        self.assertEqual(read(name), (evidence / name).read_bytes())
                    self.assertIn(b"Mozilla", read(package.NOTICE_README).replace(b"mozilla", b"Mozilla"))
                    self.assertIn(package.NOTICE_README.encode(), read("INSTALL.txt"))
        for p in evidence.iterdir():
            (self.out / p.name).write_bytes(p.read_bytes())
        root = self.root / "with-notices"
        root.mkdir()
        accept.verify_and_stage(self.out, root, REV)
        (self.out / package.MPL_SOURCE).write_bytes(b"mismatch")
        root = self.root / "bad-notices"
        root.mkdir()
        with self.assertRaisesRegex(ValueError, "Embedded notice mismatch"):
            accept.verify_and_stage(self.out, root, REV)

    def test_missing_notice_file_fails_before_output(self):
        self.shelter_inputs()
        evidence = self.root / "missing-notices"
        evidence.mkdir()
        with self.assertRaises((ValueError, FileNotFoundError)):
            self.run_pack(shelter=True, notice_dir=evidence)
        self.assertFalse(self.out.exists())

    def test_shelter_acceptance_stages_five_independent_slots(self):
        self.shelter_inputs()
        self.run_pack(shelter=True)
        # Simulate the exact three review archives added by the CI package job.
        for name in accept.OUTER:
            if not (self.out / name).exists():
                (self.out / name).write_bytes(b"license review fixture")
        sums = self.out / "SHA256SUMS.txt"
        sums.write_text("".join(f"{package.digest(self.out / n)}  {n}\n" for n in sorted(accept.OUTER)))
        accept.verify_outer(self.out, package.digest(sums))
        root = self.root / "acceptance"
        root.mkdir()
        game, launcher = accept.verify_and_stage(self.out, root, REV)
        app = root / "data/com.outbreakzones.ozlauncher"
        for slot in ("foundation", "world-dev", "outbreak-dev", "survival-dev", "shelter-dev"):
            installed = app / "versions" / slot
            self.assertEqual({p.name for p in installed.iterdir()}, accept.SHELTER if slot == "shelter-dev" else accept.GAME)
            self.assertTrue((installed / "OzGame").stat().st_mode & 0o100)
        verify(app / "repair-source/versions/shelter-dev", "linux", REV)
        manifest.verify(launcher, "linux-x86_64", REV)
        # A wrong outer pin or post-verification tampering must fail closed.
        with self.assertRaises(ValueError):
            accept.verify_outer(self.out, "b" * 64)
        before = package.digest(sums)
        (self.out / "OzGame-linux-x86_64.tar.gz").write_bytes(b"corrupt")
        with self.assertRaises(ValueError):
            accept.verify_outer(self.out, before)

    def test_acceptance_rejects_archive_symlink_and_traversal(self):
        for name, symlink in (("../escape", False), ("allowed", True)):
            archive = self.root / ("symlink.tar.gz" if symlink else "traversal.tar.gz")
            info = tarfile.TarInfo(name)
            with tarfile.open(archive, "w:gz") as opened:
                if symlink:
                    info.type = tarfile.SYMTYPE
                    info.linkname = "../escape"
                    opened.addfile(info)
                else:
                    import io
                    info.size = 1
                    opened.addfile(info, io.BytesIO(b"x"))
            with self.assertRaises(ValueError):
                accept.extract_exact(archive, self.root / ("symlink" if symlink else "traversal"), {"allowed"})
        self.assertFalse((self.root / "escape").exists())

    def test_shelter_rejects_wrong_mode_even_with_valid_checksums(self):
        self.shelter_inputs()
        folder = self.inputs / "OzGame-linux"
        (folder / "DEV-MODE.txt").write_text(f"survival-dev\n{REV}\n")
        names = {"OzGame", "OzGame.pck"} | METADATA
        (folder / "SHA256SUMS.txt").write_text(shelter_manifest(folder, names))
        with self.assertRaises(ValueError):
            self.run_pack(shelter=True)
        self.assertFalse(self.out.exists())

    def test_shelter_rejects_other_mode_revision(self):
        self.shelter_inputs()
        folder = self.inputs / "OzGame-other-windows"
        (folder / "DEV-REVISION.txt").write_text("b" * 40 + "\n")
        with self.assertRaises(ValueError):
            self.run_pack(shelter=True)
        self.assertFalse(self.out.exists())

    def test_shelter_rejects_different_valid_payloads(self):
        self.shelter_inputs()
        folder = self.inputs / "OzGame-linux"
        (folder / "OzGame.pck").write_bytes(b"other valid content")
        names = {"OzGame", "OzGame.pck"} | METADATA
        (folder / "SHA256SUMS.txt").write_text(shelter_manifest(folder, names))
        with self.assertRaisesRegex(ValueError, "differ in engine payload"):
            self.run_pack(shelter=True)
        self.assertFalse(self.out.exists())

    def test_shelter_rejects_tampered_payload(self):
        self.shelter_inputs()
        (self.inputs / "OzGame-windows/OzGame.pck").write_bytes(b"tampered")
        with self.assertRaises(ValueError):
            self.run_pack(shelter=True)
        self.assertFalse(self.out.exists())

    def test_shelter_rejects_missing_other_inventory(self):
        self.shelter_inputs()
        (self.inputs / "OzGame-other-linux/LEIA-ME.txt").unlink()
        with self.assertRaises(ValueError):
            self.run_pack(shelter=True)

    def test_shelter_incompatible_modes_rejected(self):
        with self.assertRaises(SystemExit):
            self.run_pack(survival=True, shelter=True)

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
