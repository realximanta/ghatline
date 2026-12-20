"""Synthetic APK-content fixtures, including mis-remap and stale-APK failures."""
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from android_m4_apk_audit import IMPORTED, SCRIPTS, inspect

class ApkAudit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.apk = Path(tmp.name) / "test.apk"
        self.entries = {
            "AndroidManifest.xml": b"test Android descriptor",
            "assets/project.binary": b"ECFG" + b"_" * 128,
        }
        for src, (ext, magic) in IMPORTED.items():
            name = src.rsplit("/", 1)[-1]
            dest = ".godot/imported/" + name + "-" + "a" * 32 + "." + ext
            self.entries["assets/" + src + ".import"] = f'[remap]\npath="res://{dest}"\n\x00'.encode()
            self.entries["assets/" + dest] = magic[0] + b"_" * 1024
        for part in SCRIPTS:
            source = "android_m4_" + part + ".gd"
            self.entries["assets/" + source + ".remap"] = f'[remap]\npath="res://{source}c"\n'.encode()
            self.entries["assets/" + source + "c"] = b"GDSC" + b"_" * 128

    def run_audit(self):
        with ZipFile(self.apk, "w") as z:
            for k, v in self.entries.items():
                z.writestr(k, v)
        return inspect(self.apk)

    def test_complete(self):
        self.assertEqual(self.run_audit(), len(IMPORTED) + len(SCRIPTS))
    def test_stale_android_build(self):
        del self.entries["assets/android_m4_garage.gdc"]
        with self.assertRaisesRegex(ValueError, "garage.gdc"):
            self.run_audit()
    def test_wav_instead_of_imported_sample(self):
        self.entries["assets/audio/m4/idle.wav"] = b"RIFF"
        del self.entries[next(k for k in self.entries if k.endswith(".sample") and "idle.wav" in k)]
        with self.assertRaisesRegex(ValueError, "idle.wav"):
            self.run_audit()
    def test_reject_crosswire(self):
        self.entries["assets/audio/m4/idle.wav.import"] = self.entries["assets/audio/m4/under_load.wav.import"]
        with self.assertRaisesRegex(ValueError, "incorrect import target"):
            self.run_audit()
    def test_corrupt_texture(self):
        self.entries[next(k for k in self.entries if k.endswith(".ctex"))] = b"junk"*512
        with self.assertRaisesRegex(ValueError, "malformed"):
            self.run_audit()
    def test_source_zip_not_apk(self):
        del self.entries["AndroidManifest.xml"]
        with self.assertRaisesRegex(ValueError, "not an Android APK"):
            self.run_audit()

if __name__ == "__main__":
    unittest.main()
