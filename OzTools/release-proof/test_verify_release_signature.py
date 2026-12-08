"""Temporary synthetic keys/payloads only. Never use production signing material."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import verify_release_signature as v

class SignatureTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="oz-signature-test-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.package = self.root / "package"
        self.package.mkdir()
        self.private = self.root / "private.pem"
        self.public = self.root / "public.pem"
        v.openssl("genpkey", "-algorithm", "ED25519", "-out", self.private)
        v.openssl("pkey", "-in", self.private, "-pubout", "-out", self.public)
        self.kid = v.key_id(self.public.read_bytes())
        self.manifest = {"schema": 1, "kind": "oz-foundation-release", "key_id": self.kid,
                         "version": "0.1.0", "platform": "linux-x86_64", "revision": "a"*40,
                         "sequence": 7, "files": []}
        for name in sorted(v.PLATFORMS["linux-x86_64"]):
            data = ("synthetic fixture " + name).encode()
            (self.package/name).write_bytes(data)
            self.manifest["files"].append({"name": name, "size": len(data),
                                          "sha256": hashlib.sha256(data).hexdigest()})
        self.sign()

    def sign(self, raw=None):
        message = self.package/v.MANIFEST
        message.write_bytes(raw if raw is not None else json.dumps(self.manifest, sort_keys=True).encode())
        v.openssl("pkeyutl", "-sign", "-rawin", "-inkey", self.private, "-in", message,
                  "-out", self.package/v.SIGNATURE)

    def verify(self, **overrides):
        args = dict(directory=self.package, public_key=self.public, expected_key_id=self.kid,
                    platform="linux-x86_64", version="0.1.0", revision="a"*40, min_sequence=7)
        args.update(overrides)
        return v.verify(**args)

    def test_valid(self):
        self.assertEqual(self.verify()["sequence"], 7)

    def test_modified_manifest(self):
        message = self.package/v.MANIFEST
        message.write_bytes(message.read_bytes() + b" ")
        with self.assertRaises(ValueError): self.verify()

    def test_modified_signature(self):
        sig = self.package/v.SIGNATURE
        raw = bytearray(sig.read_bytes())
        raw[0] ^= 1
        sig.write_bytes(raw)
        with self.assertRaises(ValueError): self.verify()

    def test_modified_payload(self):
        (self.package/"OzGame.pck").write_bytes(b"changed")
        with self.assertRaises(ValueError): self.verify()

    def test_wrong_public_key(self):
        another = self.root/"another.pem"
        public = self.root/"another-public.pem"
        v.openssl("genpkey", "-algorithm", "ED25519", "-out", another)
        v.openssl("pkey", "-in", another, "-pubout", "-out", public)
        with self.assertRaises(ValueError): self.verify(public_key=public)
        with self.assertRaises(ValueError): self.verify(public_key=public, expected_key_id=v.key_id(public.read_bytes()))

    def test_package_supplied_key(self):
        embedded = self.package/"public.pem"
        embedded.write_bytes(self.public.read_bytes())
        with self.assertRaises(ValueError): self.verify(public_key=embedded)

    def test_wrong_identity(self):
        for fields in ({"platform":"windows-x86_64"}, {"revision":"b"*40}, {"version":"0.2.0"}):
            with self.subTest(fields=fields), self.assertRaises(ValueError): self.verify(**fields)

    def test_rollback(self):
        with self.assertRaises(ValueError): self.verify(min_sequence=8)

    def test_signed_traversal(self):
        self.manifest["files"][0]["name"] = "../outside"
        self.sign()
        with self.assertRaises(ValueError): self.verify()

    def test_signed_duplicate(self):
        self.manifest["files"][1] = dict(self.manifest["files"][0])
        self.sign()
        with self.assertRaises(ValueError): self.verify()

    def test_signed_duplicate_json_key(self):
        raw = json.dumps(self.manifest).encode().replace(b'"schema": 1', b'"schema": 1, "schema": 1')
        self.sign(raw)
        with self.assertRaises(ValueError): self.verify()

    def test_extra_or_missing_file(self):
        extra = self.package/"unexpected.txt"
        extra.write_bytes(b"extra")
        with self.assertRaises(ValueError): self.verify()
        extra.unlink()
        (self.package/"OzGame.pck").unlink()
        with self.assertRaises(ValueError): self.verify()

    def test_symlink(self):
        path = self.package/"OzGame"
        data = path.read_bytes()
        outside = self.root/"outside"
        outside.write_bytes(data)
        path.unlink()
        path.symlink_to(outside)
        with self.assertRaises(ValueError): self.verify()

    def test_non_ed25519_key(self):
        private, public = self.root/"ec.pem", self.root/"ec-public.pem"
        v.openssl("genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", private)
        v.openssl("pkey", "-in", private, "-pubout", "-out", public)
        with self.assertRaises(ValueError): v.key_id(public.read_bytes())

if __name__ == "__main__":
    unittest.main()
