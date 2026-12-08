import importlib.util
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

path = Path(__file__).resolve().parents[1] / "scripts" / "check_toolchain.py"
spec = importlib.util.spec_from_file_location("check_toolchain", path)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

class PreflightTests(unittest.TestCase):
    @patch.object(mod.shutil, "which", return_value=None)
    def test_missing(self, which):
        self.assertEqual(mod.probe("x", ["x"], r"(.*)")["status"], "missing")

    @patch.object(mod.shutil, "which", return_value="/fake/x")
    @patch.object(mod.subprocess, "run")
    def test_matching_and_mismatch(self, run, which):
        run.return_value = subprocess.CompletedProcess([], 0, "v24.23.0\n", "")
        self.assertEqual(mod.probe("Node", ["node"], r"^v(\d+\.\d+\.\d+)", "24.23.0")["status"], "pass")
        self.assertEqual(mod.probe("Node", ["node"], r"^v(\d+\.\d+\.\d+)", "24.22.0")["status"], "mismatch")

    @patch.object(mod.shutil, "which", return_value="/fake/x")
    @patch.object(mod.subprocess, "run", side_effect=subprocess.TimeoutExpired("x", 15))
    def test_timeout(self, run, which):
        self.assertEqual(mod.probe("x", ["x"], r"(.*)")["status"], "error")

    @patch.object(mod.shutil, "which", return_value="/fake/x")
    @patch.object(mod.subprocess, "run")
    def test_failed_command(self, run, which):
        run.return_value = subprocess.CompletedProcess([], 1, "1.2.3", "")
        self.assertEqual(mod.probe("x", ["x"], r"(\d+\.\d+\.\d+)")["status"], "error")

if __name__ == "__main__":
    unittest.main()
