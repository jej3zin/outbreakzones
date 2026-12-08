import base64
import hashlib
import io
import json
import tarfile
import unittest
from collect_npm_godot_notices import archive_notices

def fixture(path="package/LICENSE", name="example"):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w:gz") as archive:
        for filename, data in (("package/package.json", json.dumps({"name": name, "version": "1.0.0", "license": "MIT"}).encode()), (path, b"original license\n")):
            info = tarfile.TarInfo(filename)
            info.size = len(data)
            archive.addfile(info, io.BytesIO(data))
    data = stream.getvalue()
    return data, {"integrity": "sha512-" + base64.b64encode(hashlib.sha512(data).digest()).decode(), "version": "1.0.0", "license": "MIT"}

class ArchiveTests(unittest.TestCase):
    def test_exact_notice(self):
        data, entry = fixture()
        self.assertEqual(archive_notices(data, "example", entry), {"package/LICENSE": b"original license\n"})

    def test_digest_identity_path_and_missing_notice(self):
        data, entry = fixture()
        with self.assertRaises(ValueError):
            archive_notices(data + b"x", "example", entry)
        for path, name in (("package/LICENSE", "wrong"), ("package/../LICENSE", "example"), ("package/README", "example")):
            data, entry = fixture(path, name)
            with self.assertRaises(ValueError):
                archive_notices(data, "example", entry)

if __name__ == "__main__":
    unittest.main()
