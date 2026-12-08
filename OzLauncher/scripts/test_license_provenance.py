import hashlib
import io
import json
from pathlib import Path
import tarfile
import tempfile
import unittest
from unittest.mock import patch
import license_provenance as lp

def archive(name="example", version="1.0.0"):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as t:
        files = {"Cargo.toml": f'[package]\nname="{name}"\nversion="{version}"\nlicense="MIT"\nrepository="https://github.com/example/project"\n'.encode(),
                 ".cargo_vcs_info.json": json.dumps({"git": {"sha1": "a" * 40}, "path_in_vcs": "crates/example"}).encode()}
        for filename, payload in files.items():
            entry = tarfile.TarInfo(f"{name}-{version}/{filename}")
            entry.size = len(payload)
            t.addfile(entry, io.BytesIO(payload))
    return buf.getvalue()

class ProvenanceTests(unittest.TestCase):
    def test_reject_untrusted_repo_and_vcs(self):
        self.assertIsNone(lp.safe_repo("https://github.com.evil.invalid/a/b"))
        self.assertIsNone(lp.safe_repo("https://github.com/a/.."))
        self.assertEqual(lp.upstream_paths({"git": {"sha1": "a"*40, "dirty": True}}), (None, []))
        self.assertEqual(lp.upstream_paths({"git": {"sha1": "a"*40}, "path_in_vcs": "../bad"}), (None, []))

    def test_archive_identity(self):
        with self.assertRaises(ValueError):
            lp.parse_archive(archive("other"), "example", "1.0.0")
        manifest, vcs = lp.parse_archive(archive(), "example", "1.0.0")
        self.assertEqual(manifest["license"], "MIT")
        self.assertEqual(vcs["git"]["sha1"], "a"*40)

    def test_verified_evidence(self):
        payload = archive()
        lock = {("example", "1.0.0", lp.REGISTRY): {"checksum": hashlib.sha256(payload).hexdigest()}}
        def fetch(url, limit):
            if url.startswith("https://static.crates.io/"):
                return payload
            if url.endswith("/" + "a"*40 + "/LICENSE"):
                return b"fixture-license"
            return None
        with tempfile.TemporaryDirectory() as directory, patch.dict(lp.PENDING, {"example": "1.0.0"}, clear=True):
            output = Path(directory) / "evidence"
            r = lp.collect(lock, output, fetch)
            self.assertEqual(r["summary"]["archives_verified"], 1)
            self.assertEqual(r["summary"]["with_upstream_candidates"], 1)
            self.assertEqual((output / r["packages"][0]["candidate_texts"][0]["evidence"]).read_bytes(), b"fixture-license")

    def test_reviewed_repo_requires_exact_archive_and_upstream_identity(self):
        payload = archive()
        digest = hashlib.sha256(payload).hexdigest()
        lock = {("example", "1.0.0", lp.REGISTRY): {"checksum": digest}}
        manifest = {"name": "example", "version": "1.0.0", "license": "MIT"}
        vcs = {"git": {"sha1": "a"*40}, "path_in_vcs": "crates/example"}
        key = ("example", "1.0.0", digest, "a"*40, "crates/example")
        for identity_ok, exact_tuple, expected_candidates in ((True, True, 1), (False, True, 0), (True, False, 0)):
            def fetch(url, limit):
                if url.startswith("https://static.crates.io/"):
                    return payload
                if url.endswith("/Cargo.toml"):
                    name = "example" if identity_ok else "other"
                    return ('[package]\\nname="' + name + '"\\nversion="1.0.0"\\nlicense="MIT"\\n').encode()
                if url.endswith("/" + "a"*40 + "/LICENSE"):
                    return b"fixture-license"
                return None
            with tempfile.TemporaryDirectory() as directory, patch.dict(lp.PENDING, {"example": "1.0.0"}, clear=True), patch.dict(lp.REVIEWED_REPOS, {key: "example/project"} if exact_tuple else {}, clear=True), patch.object(lp, "parse_archive", return_value=(manifest, vcs)):
                r = lp.collect(lock, Path(directory)/"evidence", fetch)
                self.assertEqual(r["summary"]["with_upstream_candidates"], expected_candidates)
                self.assertEqual("repository_resolution" in r["packages"][0], bool(expected_candidates))

    def test_wrong_digest_fails_closed(self):
        lock = {("example", "1.0.0", lp.REGISTRY): {"checksum": "0"*64}}
        with tempfile.TemporaryDirectory() as directory, patch.dict(lp.PENDING, {"example": "1.0.0"}, clear=True):
            with self.assertRaises(ValueError):
                lp.collect(lock, Path(directory)/"evidence", lambda url, limit: archive())

if __name__ == "__main__":
    unittest.main()
