import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
from unittest.mock import patch

HELPER = Path(__file__).resolve().parents[1] / "tools/private_io.py"
spec = importlib.util.spec_from_file_location("private_io", HELPER)
io = importlib.util.module_from_spec(spec)
spec.loader.exec_module(io)


class PrivateTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.env = dict(HOME=str(self.home), XDG_STATE_HOME=str(self.home / "state"),
                        XDG_CACHE_HOME=str(self.home / "cache"))
        (self.home / "Music").mkdir()

    def run_helper(self, ok=True, **args):
        result = subprocess.run(["/usr/bin/python3", "-I", str(HELPER)], env=self.env,
                                input=json.dumps(args), text=True, capture_output=True, timeout=12)
        self.assertEqual(ok, result.returncode == 0, result.stderr)
        self.assertEqual(result.stderr, "")
        if ok:
            return json.loads(result.stdout)
        self.assertEqual(result.stdout, "")

    def test_private_storage(self):
        row = dict(app="sample", title="Track", artist="Artist", at=int(time.time()))
        self.assertEqual(self.run_helper(operation="append", days=1, add=row), [row])
        path = self.home / "state/omarchy-rubato/history.json"
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        self.assertEqual(path.parent.stat().st_mode & 0o777, 0o700)
        self.assertEqual(self.run_helper(operation="remove", days=1, remove="sample"), [])
        self.run_helper(operation="append", days=1, add=dict(row, at=0))
        self.assertEqual(self.run_helper(operation="read", days=1), [])
        path.write_text("{")
        self.run_helper(False, operation="read", days=1)
        self.assertEqual(path.read_text(), "{")
        self.run_helper(operation="clear")
        self.assertFalse(path.exists())

    def test_network(self):
        for bad in ("http://example.org/", "https://localhost:8443/", "https://user@localhost/",
                    "https://127.0.0.1/", "https://[::1]/", "https://169.254.169.254/"):
            self.run_helper(False, operation="cover", url=bad, remote=True)
        with patch.object(io, "connect", side_effect=AssertionError()):
            with self.assertRaises(ValueError):
                io.cover({"url": "https://example.org/a", "remote": False})

    def test_paths(self):
        path = self.home / "Music" / "image.png"
        path.write_text("<svg/>")
        for bad in (path.as_uri(), "file:///etc/passwd", "data:text/plain,abc", "file://server/a"):
            self.run_helper(False, operation="cover", url=bad)
        path.unlink()
        path.symlink_to("/etc/passwd")
        self.run_helper(False, operation="cover", url=path.as_uri())

    def test_image(self):
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        path = self.home / "Music" / "cover.png"
        for size in (800, 3100):
            image = GdkPixbuf.Pixbuf.new(GdkPixbuf.Colorspace.RGB, False, 8, size, 100)
            image.fill(0x00cc99ff)
            image.savev(str(path), "png", [], [])
            result = self.run_helper(size == 800, operation="cover", url=path.as_uri())
            if result:
                clean = Path(result.removeprefix("file://"))
                self.assertEqual(clean.parent, self.home / "cache/omarchy-rubato")
                self.assertEqual(GdkPixbuf.Pixbuf.new_from_file(str(clean)).get_width(), 512)


if __name__ == "__main__":
    unittest.main()
