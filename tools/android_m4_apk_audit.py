"""Check the *exported bytes* of a GHATLINE Android playtest APK; run after apksigner verify.

Standard library only, no credentials or Android SDK required. This checks
content against the matching game source, not the APK signature, licence provenance, or runtime performance.
"""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
from zipfile import ZipFile, BadZipFile
import re
import sys

IMPORTED = {
    "audio/m4/idle.wav": ("sample", (b"RSRC", b"RSCC")),
    "audio/m4/under_load.wav": ("sample", (b"RSRC", b"RSCC")),
    "audio/m4/tyre_scrub.wav": ("sample", (b"RSRC", b"RSCC")),
    "visual/m4/asphalt_01.jpg": ("ctex", (b"GST2",)),
    "visual/m4/rock_face_03.jpg": ("ctex", (b"GST2",)),
    "visual/mobile/alpine_day_sky.jpg": ("ctex", (b"GST2",)),
}
SCRIPTS = ("atmosphere", "car", "world", "touch_walk", "touch_actions", "menu",
           "garage", "modes", "navigation", "world_options", "perf", "mirrors")


CORE_SCRIPTS = ("cell.gd", "pass.gd")
GROUND_SHADER = "visual/ground.gdshader"
PROJECT = Path(__file__).resolve().parents[1] / "game"


def inspect(apk: Path, project: Path = PROJECT) -> int:
    with ZipFile(apk) as z:
        counts = Counter(z.namelist())

        def read(name, max_bytes=None):
            if counts[name] != 1:
                raise ValueError(f"{name}: expected one entry, found {counts[name]}")
            info = z.getinfo(name)
            if max_bytes and info.file_size > max_bytes:
                raise ValueError(f"{name}: exceeds expected media size")
            # Full read validates the CRC as well as the bytes below.
            return z.read(info)

        def payload(path, magic, minimum=64):
            data = read("assets/" + path, 32 * 1024 * 1024)
            if len(data) < minimum or not data.startswith(magic):
                raise ValueError(f"{path}: missing or malformed resource payload")

        def ref(name):
            text = read("assets/" + name, 16384).rstrip(b"\x00").decode("utf-8")
            links = re.findall(r'^path="res://([^"\r\n]+)"$', text, re.M)
            if len(links) != 1:
                raise ValueError(f"{name}: expected one default Godot remap")
            return links[0]

        if counts["AndroidManifest.xml"] != 1:
            raise ValueError("not an Android APK: missing or duplicate AndroidManifest.xml")
        payload("project.binary", b"ECFG")
        for src, (ext, magic) in IMPORTED.items():
            target = ref(src + ".import")
            filename = re.escape(src.rsplit("/", 1)[-1])
            if not re.fullmatch(rf"\.godot/imported/{filename}-[0-9a-f]{{32}}\.{ext}", target):
                raise ValueError(f"{src}: incorrect import target {target!r}")
            payload(target, magic, 1024)
        for script in (*CORE_SCRIPTS, *(f"android_m4_{part}.gd" for part in SCRIPTS)):
            target = ref(script + ".remap")
            if target != script + "c":
                raise ValueError(f"{script}: incorrect bytecode remap {target!r}")
            payload(target, b"GDSC")
        # The Compatibility APK stores this shader as source, not an import remap.
        shader = read("assets/" + GROUND_SHADER, 1024 * 1024)
        if not shader or shader != (project / GROUND_SHADER).read_bytes():
            raise ValueError(f"{GROUND_SHADER}: exported shader differs from the selected project")
    return len(IMPORTED) + len(SCRIPTS) + len(CORE_SCRIPTS) + 1


def main(args=None):
    p = ArgumentParser(description=__doc__)
    p.add_argument("apk", type=Path)
    p.add_argument("--project", type=Path, default=PROJECT, help="Matching Godot project directory (default: this checkout's game/)")
    a = p.parse_args(args)
    try:
        count = inspect(a.apk, a.project)
    except (OSError, ValueError, BadZipFile, KeyError) as err:
        print(f"Android APK content audit failed: {err}", file=sys.stderr)
        return 1
    print(f"Android APK content audit: {count} packaged resources verified.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
