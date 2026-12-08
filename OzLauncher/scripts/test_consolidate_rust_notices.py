import hashlib
from pathlib import Path
import tempfile
import unittest
from consolidate_rust_notices import checked_bytes

class NoticeReviewTests(unittest.TestCase):
    def test_preserve_exact_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            payload = b"license\r\n"
            (root / "source.txt").write_bytes(payload)
            digest = hashlib.sha256(payload).hexdigest()
            self.assertEqual(checked_bytes(root, "source.txt", digest, len(payload)), payload)
            for path, sha, size in (("../source.txt", digest, len(payload)), ("source.txt", "0"*64, len(payload)), ("source.txt", digest, 1)):
                with self.assertRaises(ValueError):
                    checked_bytes(root, path, sha, size)

if __name__ == "__main__":
    unittest.main()
