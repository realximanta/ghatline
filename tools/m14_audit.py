#!/usr/bin/env python3
"""Audit GHATLINE Windows candidate contents. Build-time only; never publishes.

Run on the packaging host AFTER both executables and all notices are staged.
Uses Python standard library, Git and binutils objdump (for linked DLL imports).
The packaging/checksum tool owns archive layout, hashes for every file, etc.
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT = "4.8-stable"
GODOT_SOURCE = f"https://github.com/godotengine/godot/tree/{GODOT}"
NOTICES = {
    "LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "COPYRIGHT.txt": "6acd88cfabbcdca0e435cb90b2f90145e06bdd84231b63a420a9ee3585f1a07a",
    "AUTHORS.md": "8f8ef98a147594b07b35f56640823411ef8f84a34a9ce9453eb64921a2c8a6c2",
}
# Official Windows x64 RELEASE template, not an arbitrary binary renamed to Ghatline.exe.
# Valid while export_presets.cfg keeps an external PCK, no signing/resource edits.
TEMPLATE_HASH = "582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb"
# Each file is pinned and source-linked. For a hand-authored vector, the SVG
# itself is the editable source; do not permit arbitrary .svg or .import files.
REVIEWED_ART = {
    "game/android_icon.svg": ("785fe1aff4202cf3a8c801050214f6acc3cf14bcfa2a294896258aabffc52d7c",
                              "game/android_icon.svg"),
    "game/visual/surface_tile.png": ("15340aeaf14f74b0d3e2cf1eeb651320217fed2c386265b417565c8abadc0fee",
                                     "tools/m61_surface_tile.py"),
    "game/visual/alpine_cirrus.png": ("0612bd2f51633151dd2aea38be48e35776ec471516e26c382e9a178a980b7493",
                                     "game/visual/source/bake_cirrus.py"),
}
# Android M4 source is public. Only this explicitly redistributable inventory is accepted.
REVIEWED_EXTERNAL = {
    "game/visual/mobile/alpine_day_sky.jpg": ("8f6bbb64cfce734970177d0b7dd90e24fda42c94f7ab80407b5f5dcf4d9cef9e", "docs/assets/android-m4-sky.md", "Greg Zaal and Jarod Guest"),
    "game/visual/m4/asphalt_01.jpg": ("43e3de11e60cc91ad0870f8ea8104305f17d46957d16f05543b71832176a9a3a", "docs/assets/M4-TERRAIN.md", "Poly Haven"),
    "game/visual/m4/rock_face_03.jpg": ("cb0bc16324dffacaccdd90834b7ff097f16e8e0b33df67d8fa19d737ada67eb2", "docs/assets/M4-TERRAIN.md", "Poly Haven"),
    "game/audio/m4/idle.wav": ("fcd57696794fbcf7b883103c89c48c079dd48b4ee805aedd4a9b68c59bd4a7e7", "docs/audio/android-m4-stock.md", "seth-m"),
    "game/audio/m4/under_load.wav": ("82180a74d5fbf7233472d5e693d767bb65b6e6f45647d85eb0aa1ccd5ba1739f", "docs/audio/android-m4-stock.md", "domasx2"),
    "game/audio/m4/tyre_scrub.wav": ("65e8b794e30c7db4aec092bfdaff0016ca646c7a55f43ab7cac9a5d5bdc24c37", "docs/audio/android-m4-stock.md", "Dorian CLAIR"),
}
DOCS = {"ASSETS.md": "ASSETS.md", "THIRD-PARTY.md": "docs/release/THIRD-PARTY.md",
        "M14-WINDOWS.md": "docs/release/M14-WINDOWS.md"}
SOURCE_EXCEPTIONS = {"game/project.godot", "game/export_presets.cfg", "game/visual/source/bake_cirrus.py"}
# Imported modules observed on the official template and Windows SDK support for
# the first-party wheel helper. New native dependencies require explicit review.
SYSTEM_DLLS = set("""
advapi32.dll avrt.dll bcrypt.dll combase.dll comdlg32.dll crypt32.dll dinput8.dll
dwmapi.dll dwrite.dll dxgi.dll gdi32.dll hid.dll imm32.dll iphlpapi.dll kernel32.dll
msvcrt.dll ntdll.dll ole32.dll oleaut32.dll rpcrt4.dll setupapi.dll shcore.dll shell32.dll
shlwapi.dll uiautomationcore.dll user32.dll version.dll winmm.dll ws2_32.dll wsock32.dll
""".split())

class AuditError(ValueError):
    pass

def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()

def source_audit(root):
    register = (root / "ASSETS.md").read_text(encoding="utf-8")
    assets = []
    for rel, (expected, generator) in sorted(REVIEWED_ART.items()):
        path = root / rel
        if not (root / generator).is_file() or rel not in register or digest(path) != expected:
            raise AuditError(f"Unregistered, stale, or changed visual asset: {rel}")
        assets.append({"path": rel, "sha256": expected, "source": generator, "creator": "GHATLINE project"})
    for rel, (expected, provenance, creator) in sorted(REVIEWED_EXTERNAL.items()):
        path = root / rel
        source = root / provenance
        if not path.is_file() or not source.is_file() or rel not in register:
            raise AuditError(f"Missing reviewed media or provenance: {rel}")
        if expected not in source.read_text(encoding="utf-8") or digest(path) != expected:
            raise AuditError(f"Changed reviewed media or provenance: {rel}")
        assets.append({"path": rel, "sha256": expected, "source": provenance,
                       "creator": creator, "license": "CC0-1.0"})
    audited_media = REVIEWED_ART.keys() | REVIEWED_EXTERNAL.keys()
    for p in sorted((root / "game").rglob("*")):
        relative = p.relative_to(root)
        if ".godot" in relative.parts:
            continue   # engine's imported cache, not project source
        rel = relative.as_posix()
        if p.is_symlink() or rel.startswith("game/addons/"):
            raise AuditError(f"Unreviewed link or plug-in: {rel}")
        if not p.is_file():
            continue
        if (rel in audited_media or rel in SOURCE_EXCEPTIONS or
            (rel.endswith(".import") and rel.removesuffix(".import") in audited_media) or
            p.suffix in {".gd", ".gdshader", ".tscn"} or
            (p.suffix == ".uid" and p.with_suffix("").is_file())
        ):
            continue
        raise AuditError(f"Unreviewed distributable game input: {rel}. Add provenance before packaging.")
    return assets

def linked_imports(path):
    p = subprocess.run(["objdump", "-p", str(path)], text=True, capture_output=True, check=True)
    if "file format pei-x86-64" not in p.stdout:
        raise AuditError(f"Not a Windows x64 PE: {path.name}")
    names = sorted({x.lower() for x in re.findall(r"^\s*DLL Name:\s*(\S+)", p.stdout, re.M)})
    if not names:
        raise AuditError(f"No import table decoded: {path.name}")
    for n in names:
        if n not in SYSTEM_DLLS and not re.fullmatch(r"api-ms-win-[a-z0-9-]+\.dll", n):
            raise AuditError(f"{path.name} imports unreviewed {n}; document and verify its runtime license.")
    return names

def package_report(root, stage, assets):
    for filename, expected in NOTICES.items():
        if digest(stage / filename) != expected:
            raise AuditError(f"{filename}: not the unmodified {GODOT} notice")
    for name, rel in DOCS.items():
        if (root / rel).read_text(encoding="utf-8") != (stage / name).read_text(encoding="utf-8"):
            raise AuditError(f"Missing or stale project document: {name}")
    allowed_pe = {"Ghatline.exe", "GhatlineWheel.exe"}
    files = list(stage.rglob("*"))
    if any(p.is_symlink() for p in files):
        raise AuditError("Symlink not accepted in staged distribution")
    actual_pe = {p.relative_to(stage).as_posix() for p in files if p.suffix.lower() in {".exe", ".dll", ".sys", ".msi", ".pyd", ".ocx"}}
    if actual_pe != allowed_pe:
        raise AuditError(f"Unexpected native inventory: expected {sorted(allowed_pe)}, found {sorted(actual_pe)}")
    if digest(stage / "Ghatline.exe") != TEMPLATE_HASH:
        raise AuditError("Ghatline.exe differs from pinned Godot x64 release template")
    if (stage / "Ghatline.pck").stat().st_size < 4 or not (root / "tools/windows/wheel_feedback.cpp").is_file():
        raise AuditError("Missing game payload or wheel helper source")
    return {
        "format": 1, "purpose": "Internal Windows x64 playtest; not a published or signed release",
        "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip(),
        "engine": {"name": "Godot", "tag": GODOT, "source": GODOT_SOURCE,
                   "binary_sha256": TEMPLATE_HASH, "upstream_notice_sha256": NOTICES},
        "art": assets, "game_provenance": "ASSETS.md",
        "native_components": {n: {"sha256": digest(stage/n), "direct_pe_imports": linked_imports(stage/n)}
                              for n in sorted(allowed_pe)},
        "wheel_helper": {"source": "tools/windows/wheel_feedback.cpp", "os_api": "Windows.Gaming.Input",
                         "toolchain": "Windows SDK / MSVC (statically linked runtime); not an installed wheel driver"},
        "acceptance": {"physical_target_pc": "owner check required", "wheel_force": "physical hardware required",
                       "publication": "separate owner approval required"},
        "limits": "Import names are static dependencies, not runtime-loaded modules, malware or vulnerability scans, or proof of hardware support.",
    }

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--source-only", action="store_true", help="audit source art; do not write a report")
    mode.add_argument("--package-dir", type=Path, help="audit staged package and write DEPENDENCIES.json")
    args = ap.parse_args()
    try:
        assets = source_audit(ROOT)
        if args.package_dir:
            out = args.package_dir
            report = package_report(ROOT, out, assets)
            (out / "DEPENDENCIES.json").write_text(json.dumps(report, ensure_ascii=True, indent=2, sort_keys=True) + "\n", encoding="utf-8")
            print(f"GHATLINE_M14_DEPENDENCY_PASS {len(assets)} images; 3 upstream notices; 2 Windows x64 components")
        else:
            print(f"GHATLINE_M14_SOURCE_PASS {len(assets)} source-linked images")
    except (OSError, ValueError, subprocess.SubprocessError) as err:
        print(f"GHATLINE_M14_AUDIT_FAILED: {err}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
