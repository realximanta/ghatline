"""Deterministic package boundary tests (run via `python3 tools/m14_package_test.py`)."""
from pathlib import Path
import struct
import tempfile
import unittest
import warnings
from zipfile import ZipFile, ZipInfo

from m14_package import FILES, MANIFEST, extract, stage, verify


class PackageTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.folder = self.base / "payload"
        self.folder.mkdir()
        self.sha = "a" * 40
        # Tiny synthetic headers for archive-contract tests only, not a boot test.
        pe = bytearray(256)
        pe[0:2] = b"MZ"
        struct.pack_into("<I", pe, 0x3c, 0x80)
        pe[0x80:0x86] = b"PE\0\0\x64\x86"
        pe[0x98:0x9a] = b"\x0b\x02"
        for name in FILES:
            content = bytes(pe) if name.endswith(".exe") else b"sample\n"
            if name.endswith(".pck"):
                content = b"GDPCsample"
            if name == "CANDIDATE.txt":
                content = f"M14 candidate\nSource commit: {self.sha}\n".encode()
            (self.folder / name).write_bytes(content)
        stage(self.folder, self.sha)
        self.zip = self.base / "artifact.zip"
        self.dest = self.base / "GHATLINE in a folder with spaces"

    def make_zip(self, ignore="", extra=None):
        with ZipFile(self.zip, "w") as z:
            for f in self.folder.iterdir():
                if f.name != ignore:
                    z.write(f, f.name)
            if extra:
                z.writestr(*extra)

    def reject(self):
        with self.assertRaises(ValueError):
            extract(self.zip, self.dest, self.sha)
        self.assertFalse(self.dest.exists())

    def test_exact_payload_round_trip(self):
        self.make_zip()
        extract(self.zip, self.dest, self.sha)
        verify(self.dest, self.sha)
        self.assertEqual((self.folder / MANIFEST).read_bytes(), (self.dest / MANIFEST).read_bytes())

    def test_rerun_does_not_bless_changed_payload(self):
        (self.folder / "ASSETS.md").write_text("different")
        with self.assertRaises(ValueError):
            stage(self.folder, self.sha)

    def test_different_commit(self):
        with self.assertRaises(ValueError):
            verify(self.folder, "b" * 40)

    def test_extra_executable(self):
        self.make_zip(extra=("tool.exe", b"test")); self.reject()

    def test_missing_wheel_helper(self):
        self.make_zip(ignore="GhatlineWheel.exe"); self.reject()

    def test_missing_notices(self):
        self.make_zip(ignore="COPYRIGHT.txt"); self.reject()

    def test_invalid_member_name(self):
        self.make_zip(extra=("other/test.txt", b"harmless")); self.reject()

    def test_duplicate_member(self):
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            self.make_zip(extra=("PLAY.txt", b"dup"))
        self.reject()

    def test_preexisting_folder_untouched(self):
        self.make_zip()
        self.dest.mkdir()
        entry = self.dest / "player-save"
        entry.write_bytes(b"unchanged")
        with self.assertRaises(ValueError):
            extract(self.zip, self.dest, self.sha)
        self.assertEqual(entry.read_bytes(), b"unchanged")

    def test_link_refused(self):
        z = ZipInfo("PLAY.txt"); z.create_system = 3; z.external_attr = 0o120777 << 16
        self.make_zip(ignore="PLAY.txt", extra=(z,b"target")); self.reject()

    def test_hash_failure_does_not_leave_install(self):
        self.make_zip(ignore="PLAY.txt", extra=("PLAY.txt", b"changed")); self.reject()

    def test_not_amd64(self):
        f = self.folder / "Ghatline.exe"
        b = bytearray(f.read_bytes()); b[0x84:0x86] = bytes.fromhex("4c01"); f.write_bytes(b)
        with self.assertRaisesRegex(ValueError, "AMD64"):
            verify(self.folder, self.sha)

    def test_pack_must_be_valid_resource_pack(self):
        (self.folder / "Ghatline.pck").write_bytes(b"missing")
        with self.assertRaisesRegex(ValueError, "resource pack"):
            verify(self.folder, self.sha)

    def test_source_must_be_full_sha(self):
        with self.assertRaisesRegex(ValueError, "full lowercase"):
            verify(self.folder, self.sha[:7])


if __name__ == "__main__":
    unittest.main(verbosity=2)
