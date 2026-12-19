import tempfile
import unittest
from pathlib import Path

from stage_shelter_preview import EXECUTABLES, METADATA, manifest, stage, verify

REVISION = "a" * 40


class ShelterPreviewTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source = self.root / "source"
        self.source.mkdir()
        self.dest = self.root / "preview"
        self.exe = "OzGame"
        self.populate("linux")

    def populate(self, platform):
        self.exe = EXECUTABLES[platform]
        (self.source / self.exe).write_bytes(b"fixture executable")
        (self.source / "OzGame.pck").write_bytes(b"fixture pack")

    def stage(self):
        stage(self.source, self.dest, "linux", REVISION)

    def rehash(self):
        names = {self.exe, "OzGame.pck"} | METADATA
        (self.dest / "SHA256SUMS.txt").write_bytes(manifest(self.dest, names).encode())

    def test_linux_identity_and_source_preserved(self):
        before = {p.name: p.read_bytes() for p in self.source.iterdir()}
        self.stage()
        verify(self.dest, "linux", REVISION)
        self.assertEqual({p.name: p.read_bytes() for p in self.source.iterdir()}, before)
        self.assertEqual(len(list(self.dest.iterdir())), 6)
        self.assertEqual((self.dest / "OzGame").read_bytes(), before["OzGame"])

    def test_windows_identity(self):
        (self.source / self.exe).unlink()
        self.populate("windows")
        stage(self.source, self.dest, "windows", REVISION)
        verify(self.dest, "windows", REVISION)
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)

    def test_existing_destination_never_overwritten(self):
        self.stage()
        before = (self.dest / "DEV-REVISION.txt").read_bytes()
        with self.assertRaises(ValueError):
            self.stage()
        self.assertEqual((self.dest / "DEV-REVISION.txt").read_bytes(), before)

    def test_invalid_revision_no_output(self):
        with self.assertRaises(ValueError):
            stage(self.source, self.dest, "linux", "wrong")
        self.assertFalse(self.dest.exists())

    def test_source_extra_or_missing_payload(self):
        (self.source / "other").write_bytes(b"x")
        with self.assertRaises(ValueError):
            self.stage()
        (self.source / "other").unlink()
        (self.source / "OzGame.pck").unlink()
        with self.assertRaises(ValueError):
            self.stage()

    def test_empty_source_payload(self):
        (self.source / "OzGame.pck").write_bytes(b"")
        with self.assertRaises(ValueError):
            self.stage()

    def test_corruption_rejected(self):
        self.stage()
        (self.dest / "OzGame.pck").write_bytes(b"corrupt")
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)

    def test_wrong_revision_rejected(self):
        self.stage()
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", "b"*40)

    def test_wrong_mode_even_with_valid_hashes(self):
        self.stage()
        (self.dest / "DEV-MODE.txt").write_bytes(f"survival-dev\n{REVISION}\n".encode())
        self.rehash()
        with self.assertRaisesRegex(ValueError, "mode or revision"):
            verify(self.dest, "linux", REVISION)

    def test_wrong_mode_revision_even_with_valid_hashes(self):
        self.stage()
        (self.dest / "DEV-MODE.txt").write_bytes(f"shelter-dev\n{'b'*40}\n".encode())
        self.rehash()
        with self.assertRaisesRegex(ValueError, "mode or revision"):
            verify(self.dest, "linux", REVISION)

    def test_missing_or_extra_file_rejected(self):
        self.stage()
        (self.dest / "unexpected.dll").write_bytes(b"x")
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)
        (self.dest / "unexpected.dll").unlink()
        (self.dest / "DEV-MODE.txt").unlink()
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)

    def test_duplicate_checksum_rejected(self):
        self.stage()
        sums = self.dest / "SHA256SUMS.txt"
        raw = sums.read_bytes()
        sums.write_bytes(raw + raw.splitlines()[0] + b"\n")
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)

    def test_symlink_rejected(self):
        self.stage()
        path = self.dest / "DEV-MODE.txt"
        outside = self.root / "identity"
        path.rename(outside)
        try:
            path.symlink_to(outside)
        except OSError:
            self.skipTest("Symlinks unavailable on this platform")
        with self.assertRaises(ValueError):
            verify(self.dest, "linux", REVISION)


if __name__ == "__main__":
    unittest.main()
