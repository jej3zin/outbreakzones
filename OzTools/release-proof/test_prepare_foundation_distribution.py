"""Synthetic fixtures only; never sign actual release binaries in CI."""
import json
from pathlib import Path
import tempfile
import unittest

import prepare_foundation_distribution as p
import verify_release_signature as v

class DistributionTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.revision = "a"*40
        self.private = self.root / "key.pem"
        self.public = self.root / "pub.pem"
        v.openssl("genpkey", "-algorithm", "ED25519", "-out", self.private)
        v.openssl("pkey", "-in", self.private, "-pubout", "-out", self.public)
        self.kid = v.key_id(self.public.read_bytes())

    def stage(self, platform):
        launcher = self.root / "launcher"
        game = self.root / "game"
        docs = self.root / "docs"
        unsigned = self.root / "unsigned"
        for folder in (launcher, game, docs):
            folder.mkdir()
        for name in p.dev_manifest.EXPECTED[platform]:
            (launcher / name).write_bytes(("fixture " + name).encode())
        p.dev_manifest.make_manifest(launcher, platform, self.revision)
        exe = "OzGame.exe" if platform.startswith("windows") else "OzGame"
        for name in (exe, "OzGame.pck", "LEIA-ME.txt"):
            (game / name).write_bytes(("fixture " + name).encode())
        (game / "SHA256SUMS.txt").write_text("".join(f"{v.hash_file(game / n)[1]}  {n}\n" for n in (exe, "OzGame.pck")), newline="\n")
        for name in v.DISTRIBUTION_FILES:
            (docs / name).write_bytes(("synthetic document " + name).encode())
        p.stage(launcher, game, docs, unsigned, platform, self.revision)
        return unsigned

    def sign(self, unsigned, platform, **overrides):
        args = dict(unsigned=unsigned, output=self.root / "signed", private_key=self.private,
                    public_key=self.public, expected_key_id=self.kid, platform=platform,
                    version="0.1.0", revision=self.revision, sequence=1)
        args.update(overrides)
        p.sign(**args)
        return args["output"]

    def verify(self, signed, platform, schema=2):
        return v.verify(signed, self.public, self.kid, platform, "0.1.0", self.revision, 1, schema=schema)

    def test_linux_complete_and_tampered_notice(self):
        platform = "linux-x86_64"
        signed = self.sign(self.stage(platform), platform)
        self.assertEqual(len(self.verify(signed, platform)["files"]), 6)
        with self.assertRaises(ValueError):
            self.verify(signed, platform, schema=1)
        (signed / "THIRD-PARTY-NOTICES.zip").write_bytes(b"modified")
        with self.assertRaises(ValueError):
            self.verify(signed, platform)

    def test_windows_complete_and_missing_source(self):
        platform = "windows-x86_64"
        signed = self.sign(self.stage(platform), platform)
        self.assertEqual(self.verify(signed, platform)["schema"], 2)
        (signed / "CORRESPONDING-SOURCES.zip").unlink()
        with self.assertRaises(ValueError):
            self.verify(signed, platform)

    def test_wrong_key_and_existing_output(self):
        platform = "linux-x86_64"
        unsigned = self.stage(platform)
        with self.assertRaises(ValueError):
            self.sign(unsigned, platform, expected_key_id="0"*64)
        signed = self.sign(unsigned, platform)
        with self.assertRaises(FileExistsError):
            self.sign(unsigned, platform)
        self.verify(signed, platform)

    def test_foundation_patch_version(self):
        platform = "linux-x86_64"
        signed = self.sign(self.stage(platform), platform, version="0.1.1", sequence=2)
        result = v.verify(signed, self.public, self.kid, platform, "0.1.1", self.revision, 2, schema=2)
        self.assertEqual(result["version"], "0.1.1")
        with self.assertRaises(ValueError):
            v.verify(signed, self.public, self.kid, platform, "0.1.0", self.revision, 2, schema=2)

    def test_unsigned_extra_file(self):
        platform = "linux-x86_64"
        unsigned = self.stage(platform)
        (unsigned / "extra.txt").write_bytes(b"extra")
        with self.assertRaises(ValueError):
            self.sign(unsigned, platform)

if __name__ == "__main__":
    unittest.main()
