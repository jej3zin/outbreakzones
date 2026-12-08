"""Tests of graph scope and license evidence collection using local fixtures."""
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import unittest

from license_target_scope import reachable, review, candidates

SOURCE = "registry+https://example.invalid/index"

def package(name, root, license="MIT"):
    return {"id": name, "name": name, "version": "1.0.0",
            "source": None if name == "root" else SOURCE,
            "manifest_path": str(root / name / "Cargo.toml"), "license": license}

def node(name, edges):
    return {"id": name, "deps": [{"pkg": dep, "dep_kinds": [{"kind": kind}]} for dep, kind in edges]}

def fixture(root):
    packages = [package(n, root) for n in ("root", "normal", "build", "dev", "orphan", "transitive")]
    nodes = [node("root", [("normal", None), ("build", "build"), ("dev", "dev")]),
             node("normal", [("transitive", None)]), node("build", []),
             node("dev", []), node("orphan", []), node("transitive", [])]
    return {"packages": packages, "resolve": {"root": "root", "nodes": nodes}}

class TargetScopeTests(unittest.TestCase):
    def test_graph_excludes_dev_only_and_unreachable(self):
        self.assertEqual({p["name"] for p in reachable(fixture(Path("/fixture")))},
                         {"normal", "build", "transitive"})

    def test_nested_notice_and_evidence_hash(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            meta = fixture(root)
            for p in meta["packages"]:
                Path(p["manifest_path"]).parent.mkdir()
            (root / "normal" / "docs").mkdir()
            (root / "normal" / "docs" / "LICENSE-MIT").write_bytes(b"fixture-license")
            (root / "build" / "LICENSE").write_bytes(b"fixture-build")
            lock = {(p["name"], p["version"], p["source"]): {"checksum": "fixture"} for p in meta["packages"]}
            report = review(meta, lock, "x86_64-unknown-linux-gnu", root / "out")
            self.assertEqual(report["summary"]["reachable_external"], 3)
            self.assertEqual(report["missing_notice_candidates"], ["transitive 1.0.0"])
            normal = next(p for p in report["dependencies"] if p["name"] == "normal")
            item = normal["candidates"][0]
            self.assertEqual(item["source_path"], "docs/LICENSE-MIT")
            self.assertEqual(item["sha256"], hashlib.sha256(b"fixture-license").hexdigest())
            self.assertEqual((root / "out" / item["evidence_path"]).read_bytes(), b"fixture-license")

    def test_escape_custom_license_rejected(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "normal").mkdir()
            (root / "LICENSE").write_bytes(b"outside")
            p = package("normal", root)
            p["license_file"] = "../LICENSE"
            self.assertEqual(candidates(p)[1], [])

    def test_incomplete_graph_fails(self):
        meta = fixture(Path("/fixture"))
        meta["resolve"]["nodes"] = [n for n in meta["resolve"]["nodes"] if n["id"] != "normal"]
        with self.assertRaises(ValueError):
            reachable(meta)

if __name__ == "__main__":
    unittest.main()
