import unittest
from verify_survival_version import validate

class SurvivalVersionTests(unittest.TestCase):
    def test_historical_survival_metadata(self):
        # Current-tree metadata is checked by test_shelter_version; this
        # historical validator must still enforce the original 0.4.0 contract.
        validate(["0.4.0"] * 7, "branch", "survival/release-0.4.0")

    def test_exact_tag(self):
        validate(["0.4.0"] * 7, "tag", "v0.4.0")

    def test_old_or_wrong_tag(self):
        for tag in ("v0.2.0", "v0.3.0", "v0.4.1", "v0.4.0-rc4", None):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                validate(["0.4.0"] * 7, "tag", tag)

    def test_mismatch_or_missing_version(self):
        for values in (["0.4.0"] * 6, ["0.4.0"] * 6 + ["0.3.0"], ["0.4.0"] * 8):
            with self.subTest(values=values), self.assertRaises(ValueError):
                validate(values, "branch", "main")

if __name__ == "__main__":
    unittest.main()
