"""Synthetic APK-content fixtures, including mis-remap and stale-APK failures."""
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile
from android_m4_apk_audit import CORE_SCRIPTS, GROUND_SHADER, IMPORTED, SCRIPTS, inspect

class ApkAudit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.apk = Path(tmp.name) / "test.apk"
        self.project = Path(tmp.name) / "game"
        shader = self.project / GROUND_SHADER
        shader.parent.mkdir(parents=True)
        shader.write_bytes(b"shader_type spatial;\n")
        self.entries = {
            "assets/" + GROUND_SHADER: shader.read_bytes(),
            "AndroidManifest.xml": b"test Android descriptor",
            "assets/project.binary": b"ECFG" + b"_" * 128,
        }
        for src, (ext, magic) in IMPORTED.items():
            name = src.rsplit("/", 1)[-1]
            dest = ".godot/imported/" + name + "-" + "a" * 32 + "." + ext
            self.entries["assets/" + src + ".import"] = f'[remap]\npath="res://{dest}"\n\x00'.encode()
            self.entries["assets/" + dest] = magic[0] + b"_" * 1024
        for source in (*CORE_SCRIPTS, *(f"android_m4_{part}.gd" for part in SCRIPTS)):
            self.entries["assets/" + source + ".remap"] = f'[remap]\npath="res://{source}c"\n'.encode()
            self.entries["assets/" + source + "c"] = b"GDSC" + b"_" * 128

    def run_audit(self):
        with ZipFile(self.apk, "w") as z:
            for k, v in self.entries.items():
                z.writestr(k, v)
        return inspect(self.apk, self.project)

    def test_complete(self):
        self.assertEqual(self.run_audit(), len(IMPORTED) + len(SCRIPTS) + len(CORE_SCRIPTS) + 1)
    def test_stale_ground_shader(self):
        self.entries["assets/" + GROUND_SHADER] += b"// previous revision"
        with self.assertRaisesRegex(ValueError, "exported shader differs"):
            self.run_audit()

    def test_missing_actual_ground_shader(self):
        del self.entries["assets/" + GROUND_SHADER]
        with self.assertRaisesRegex(ValueError, "ground.gdshader"):
            self.run_audit()

    def test_wrong_core_script_remap(self):
        self.entries["assets/cell.gd.remap"] = self.entries["assets/pass.gd.remap"]
        with self.assertRaisesRegex(ValueError, "cell.gd: incorrect bytecode remap"):
            self.run_audit()

    def test_invalid_core_script_payload(self):
        self.entries["assets/pass.gdc"] = b"other payload" * 16
        with self.assertRaisesRegex(ValueError, "pass.gdc: missing or malformed"):
            self.run_audit()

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
