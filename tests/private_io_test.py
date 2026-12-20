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
            self.run_helper(False, operation="cover", url=bad, remote="https")
        with patch.object(io, "connect", side_effect=AssertionError()):
            with self.assertRaises(ValueError):
                io.cover({"url": "https://example.org/a", "remote": False})

    @patch.object(io.signal, "alarm")
    def test_spotify_only(self, alarm):
        allowed = "https://i.scdn.co/image/" + "a" * 40
        with patch.object(io, "connect", side_effect=AssertionError("unexpected request")):
            for bad in (allowed + "?id=x", allowed + "#x", allowed[:-1], allowed + "/extra",
                        allowed.replace("i.scdn.co", "i.scdn.co.example.org"), "https://example.org"):
                with self.assertRaises(ValueError):
                    io.cover({"url": bad, "remote": "spotify"})
        with patch.object(io, "connect") as connect, patch.object(io.http.client, "HTTPSConnection") as client:
            response = client.return_value.getresponse.return_value
            response.status = 302
            response.headers = {"Location": "https://example.org/image/" + "a" * 40}
            with self.assertRaises(ValueError):
                io.download(allowed, spotify_only=True)
            connect.assert_called_once_with("i.scdn.co")
            response.status = 200
            response.headers = io.http.client.HTTPMessage()
            response.headers["Content-Type"] = "image/jpeg"
            response.read.return_value = b"fixture"
            self.assertEqual(io.download(allowed, spotify_only=True), b"fixture")

    def test_cover_cache(self):
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        image = GdkPixbuf.Pixbuf.new(GdkPixbuf.Colorspace.RGB, False, 8, 240, 240)
        image.fill(0x1475cdff)
        jpeg = image.save_to_bufferv("jpeg", [], [])[1]
        url = "https://i.scdn.co/image/" + "a" * 40
        request = {"url": url, "remote": "spotify"}
        with patch.dict(os.environ, self.env), patch.object(io, "download", return_value=jpeg) as fetch:
            uri = io.cover(request)
            path = Path(uri.removeprefix("file://"))
            self.assertNotIn("a" * 40, path.name)
            with patch.object(io, "raster", side_effect=AssertionError("duplicate decode")):
                self.assertEqual(io.cover(request), uri)
            fetch.assert_called_once_with(url, spotify_only=True)
            with self.assertRaises(ValueError):
                io.cover(dict(request, remote="off"))
            path.write_bytes(b"invalid")
            self.assertEqual(io.cover(request), uri)
            os.utime(path, (1, 1))
            self.assertEqual(io.cover(request), uri)
            self.assertEqual(fetch.call_count, 3)
            path.unlink()
            other = self.home / "untouched"
            other.write_bytes(b"private")
            path.symlink_to(other)
            self.assertEqual(io.cover(request), uri)
            self.assertFalse(path.is_symlink())
            self.assertEqual(other.read_bytes(), b"private")
            for i in range(53):
                (path.parent / (f"{i:064x}.png")).write_bytes(b"old")
            io.cover(dict(request, url="https://example.org/one", remote="https"))
            self.assertEqual(len(io.thumbnails(path.parent)), 48)
            marker = path.parent / "keep.txt"
            marker.touch()
            self.assertTrue(self.run_helper(operation="clearCovers"))
            self.assertTrue(marker.exists())
            self.assertFalse(io.thumbnails(path.parent))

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
