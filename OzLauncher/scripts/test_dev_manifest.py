import json
from pathlib import Path
import tempfile
import unittest
from dev_manifest import EXPECTED, MANIFEST, make_manifest, verify

class ManifestTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp.name)
        self.platform = "linux-x86_64"
        self.revision = "a" * 40
        for name in EXPECTED[self.platform]:
            (self.directory / name).write_bytes(b"fixture")
        make_manifest(self.directory, self.platform, self.revision)
    def tearDown(self):
        self.temp.cleanup()
    def check(self):
        verify(self.directory, self.platform, self.revision)
    def test_valid(self):
        self.check()
    def test_corrupted_binary(self):
        (self.directory / "OzLauncher").write_bytes(b"CORRUPT")
        with self.assertRaises(ValueError): self.check()
    def test_extra_file(self):
        (self.directory / "extra").write_bytes(b"x")
        with self.assertRaises(ValueError): self.check()
    def test_wrong_revision(self):
        with self.assertRaises(ValueError):
            verify(self.directory, self.platform, "b" * 40)
    def test_missing_file(self):
        (self.directory / "Cargo.lock").unlink()
        with self.assertRaises(ValueError): self.check()
    def test_traversal(self):
        path = self.directory / MANIFEST
        data = json.loads(path.read_text())
        data["files"][0]["name"] = "../outside"
        path.write_text(json.dumps(data))
        with self.assertRaises(ValueError): self.check()
    def test_duplicate(self):
        path = self.directory / MANIFEST
        data = json.loads(path.read_text())
        data["files"][1] = dict(data["files"][0])
        path.write_text(json.dumps(data))
        with self.assertRaises(ValueError): self.check()
    def test_changed_checksum_list(self):
        (self.directory / "SHA256SUMS.txt").write_text("invalid")
        with self.assertRaises(ValueError): self.check()
if __name__ == "__main__":
    unittest.main()
