import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile
import prepare_distribution_review as review

class ReviewTests(unittest.TestCase):
    def test_checked_notice(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            data = b"license text\n"
            (root / "notice.txt").write_bytes(data)
            sha = hashlib.sha256(data).hexdigest()
            self.assertEqual(review.checked(root, "notice.txt", sha), data)
            for name, digest in (("../notice.txt", sha), ("notice.txt", "0"*64)):
                with self.assertRaises(ValueError):
                    review.checked(root, name, digest)

    def test_source_and_notice_archives(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            rust = root / "oz-rust-notice-review"
            other = root / "oz-npm-godot-notice-review"
            (rust / "texts").mkdir(parents=True)
            other.mkdir()
            data, source = b"MPL fixture", b"source fixture"
            digest, source_sha = (hashlib.sha256(x).hexdigest() for x in (data, source))
            (rust / "texts" / "notice.txt").write_bytes(data)
            package = {"name":"example", "version":"1.0.0", "source":review.REGISTRY,
                       "crate_sha256":source_sha, "declared_license":"MPL-2.0",
                       "notices":[{"file":"texts/notice.txt","sha256":digest}]}
            for target in review.TARGETS:
                (rust / (target+".json")).write_text(json.dumps([package]))
            (rust / "SUMMARY.json").write_text(json.dumps({"release_approved":False,
                "targets":{t:{"dependencies":1,"without_text_or_incomplete_scan":[]} for t in review.TARGETS}}))
            (other / "report.json").write_text(json.dumps({"release_approved":False,"npm":[],"godot":[]}))
            lock = root / "Cargo.lock"
            lock.write_text(f'[[package]]\nname = "example"\nversion = "1.0.0"\nsource = "{review.REGISTRY}"\nchecksum = "{source_sha}"\n')
            output = root / "out"
            review.build(root, lock, output, lambda *args: source)
            with ZipFile(output / "MPL-SOURCE-REVIEW.zip") as z:
                self.assertEqual(z.read("example-1.0.0.crate"), source)
            with ZipFile(output / ("NOTICE-REVIEW-"+review.TARGETS[0]+".zip")) as z:
                self.assertEqual(z.read("rust/texts/notice.txt"), data)
            self.assertFalse(json.loads((output/"STATUS.json").read_text())["release_approved"])
            with self.assertRaises(ValueError):
                review.build(root, lock, root/"bad", lambda *args: b"bad")

if __name__ == "__main__":
    unittest.main()
