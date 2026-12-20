"""Synthetic reject/pass tests for package policy. No installed toolchain or wheel implied."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import m14_audit as a


class Candidate(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.out = self.root / "out"
        self.out.mkdir()
        for asset, (_, generator, *_) in (a.REVIEWED_ART | a.REVIEWED_EXTERNAL).items():
            for path in [asset, generator]:
                (self.root / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(a.ROOT / path, self.root / path)
        for dest, path in a.DOCS.items():
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(a.ROOT / path, self.root / path)
            shutil.copyfile(self.root / path, self.out / dest)
        (self.root / "tools/windows").mkdir()
        (self.root / "tools/windows/wheel_feedback.cpp").write_text("// fixture")
        notices = {}
        for name in a.NOTICES:
            data = ("sample - not shipped: " + name).encode()
            (self.out / name).write_bytes(data)
            notices[name] = hashlib.sha256(data).hexdigest()
        for name in ("Ghatline.exe", "GhatlineWheel.exe", "Ghatline.pck"):
            (self.out / name).write_bytes(b"fixture: " + name.encode())
        for name, value in [("NOTICES", notices), ("TEMPLATE_HASH", a.digest(self.out / "Ghatline.exe"))]:
            h = patch.object(a, name, value)
            h.start()
            self.addCleanup(h.stop)

    def report(self):
        with patch.object(a, "linked_imports", return_value=["kernel32.dll"]), \
             patch.object(subprocess, "check_output", return_value="a" * 40):
            return a.package_report(self.root, self.out, a.source_audit(self.root))

    def test_clean_report(self):
        result = self.report()
        self.assertEqual(set(result["native_components"]), {"Ghatline.exe", "GhatlineWheel.exe"})
        self.assertEqual({item["path"] for item in result["art"]}, a.REVIEWED_ART.keys() | a.REVIEWED_EXTERNAL.keys())
        self.assertEqual(sum(item.get("license") == "CC0-1.0" for item in result["art"]), len(a.REVIEWED_EXTERNAL))
        self.assertIn("owner", result["acceptance"]["publication"])

    def test_changed_external_audio(self):
        (self.root / "game/audio/m4/idle.wav").write_bytes(b"unexpected recording")
        with self.assertRaisesRegex(a.AuditError, "Changed reviewed media"):
            self.report()

    def test_new_asset(self):
        (self.root / "game/visual/stray.ogg").write_bytes(b"sound")
        with self.assertRaisesRegex(a.AuditError, "Unreviewed distributable"):
            self.report()

    def test_new_plugin(self):
        (self.root / "game/addons").mkdir()
        (self.root / "game/addons/unknown.gd").write_text("extends Resource")
        with self.assertRaisesRegex(a.AuditError, "plug-in"):
            self.report()

    def test_reviewed_vector_and_import_sidecar(self):
        (self.root / "game/android_icon.svg.import").write_text("fixture import metadata")
        self.report()

    def test_unreviewed_vector_and_import_sidecar(self):
        for name in ("other.svg", "other.svg.import"):
            with self.subTest(name=name):
                p = self.root / "game" / name
                p.write_text("unreviewed")
                with self.assertRaisesRegex(a.AuditError, "Unreviewed distributable"):
                    self.report()
                p.unlink()

    def test_changed_vector(self):
        (self.root / "game/android_icon.svg").write_text("<svg/>")
        with self.assertRaisesRegex(a.AuditError, "visual asset"):
            self.report()

    def test_changed_texture(self):
        (self.root / "game/visual/surface_tile.png").write_bytes(b"wrong")
        with self.assertRaisesRegex(a.AuditError, "visual asset"):
            self.report()

    def test_absent_or_replaced_credit(self):
        n = self.out / "COPYRIGHT.txt"
        n.unlink()
        with self.assertRaises(FileNotFoundError):
            self.report()
        n.write_bytes(b"not the third-party notices")
        with self.assertRaisesRegex(a.AuditError, "unmodified"):
            self.report()

    def test_nonmatching_template(self):
        (self.out / "Ghatline.exe").write_bytes(b"modified template")
        with self.assertRaisesRegex(a.AuditError, "release template"):
            self.report()

    def test_extra_nested_dll(self):
        (self.out / "bin").mkdir()
        (self.out / "bin/unknown.dll").touch()
        with self.assertRaisesRegex(a.AuditError, "native inventory"):
            self.report()

    def test_omitted_helper(self):
        (self.out / "GhatlineWheel.exe").unlink()
        with self.assertRaisesRegex(a.AuditError, "native inventory"):
            self.report()

    def test_stale_doc(self):
        (self.out / "ASSETS.md").write_text("old")
        with self.assertRaisesRegex(a.AuditError, "stale project document"):
            self.report()

    def test_import_names(self):
        def imports(lines):
            fake = subprocess.CompletedProcess([], 0, "file format pei-x86-64\n" + lines, "")
            with patch.object(subprocess, "run", return_value=fake):
                return a.linked_imports(Path("fixture.exe"))
        self.assertEqual(imports(" DLL Name: kernel32.dll\n DLL Name: KERNEL32.dll\n"), ["kernel32.dll"])
        with self.assertRaisesRegex(a.AuditError, "No import"):
            imports("")
        with self.assertRaisesRegex(a.AuditError, "imports unreviewed"):
            imports(" DLL Name: VCRUNTIME140D.dll\n")


if __name__ == "__main__":
    unittest.main()
