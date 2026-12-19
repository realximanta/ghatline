"""Create/check a portable build manifest; extract only the audited root inventory."""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import stat
import tempfile
from zipfile import ZipFile

FILES = frozenset({
    "Ghatline.exe", "Ghatline.pck", "GhatlineWheel.exe", "ASSETS.md", "PLAY.txt",
    "CANDIDATE.txt", "LICENSE.txt", "COPYRIGHT.txt", "AUTHORS.md",
    "M14-WINDOWS.md", "THIRD-PARTY.md", "DEPENDENCIES.json",
})
MANIFEST = "SHA256SUMS.txt"
CHUNK = 1024 * 1024
MAX_TOTAL = 512 * CHUNK
MAX_SMALL = 2 * CHUNK


def require(ok: bool, why: str) -> None:
    if not ok:
        raise ValueError(why)


def source_arg(sha: str) -> str:
    require(bool(re.fullmatch(r"[0-9a-f]{40}", sha)), "Expected a full lowercase Git source commit")
    return sha


def digest(f: Path) -> str:
    h = hashlib.sha256()
    with f.open("rb") as reader:
        for chunk in iter(lambda: reader.read(CHUNK), b""):
            h.update(chunk)
    return h.hexdigest()


def platform_checks(folder: Path, sha: str) -> None:
    for name in ["Ghatline.exe", "GhatlineWheel.exe"]:
        with (folder / name).open("rb") as reader:
            require(reader.read(2) == b"MZ", f"Missing executable header: {name}")
            reader.seek(0x3C)
            offset = reader.read(4)
            require(len(offset) == 4, f"Missing PE offset: {name}")
            reader.seek(int.from_bytes(offset, "little"))
            require(reader.read(6) == b"PE\x00\x00\x64\x86", f"Expected Windows AMD64 executable: {name}")
            reader.seek(18, os.SEEK_CUR)
            require(reader.read(2) == b"\x0b\x02", f"Expected 64-bit optional header: {name}")
    with (folder / "Ghatline.pck").open("rb") as f:
        require(f.read(4) == b"GDPC", "Missing Godot resource pack signature")
    candidate = (folder / "CANDIDATE.txt").read_text(encoding="utf-8").splitlines()
    require(candidate.count("Source commit: " + source_arg(sha)) == 1, "Candidate source does not match expected checkout")
    require(any("M14" in line and "candidate" in line.lower() for line in candidate), "Missing M14 candidate label")


def check_names(names, expected) -> None:
    actual = list(names)
    require(len(actual) == len(expected) and set(actual) == expected,
            f"Payload inventory differs (missing {sorted(expected - set(actual))}; "
            f"unexpected {sorted(set(actual) - expected)}; duplicates are forbidden)")


def size_ok(name: str, size: int) -> None:
    limit = MAX_TOTAL if name in {"Ghatline.exe", "Ghatline.pck", "GhatlineWheel.exe"} else MAX_SMALL
    require(0 < size <= limit, f"Out-of-budget file: {name}")


def inspect(folder: Path, sha: str, has_manifest: bool) -> None:
    expected = FILES | ({MANIFEST} if has_manifest else set())
    files = list(folder.iterdir())
    check_names([f.name for f in files], expected)
    for f in files:
        require(not f.is_symlink() and f.is_file(), f"Not a regular payload file: {f.name}")
        size_ok(f.name, f.stat().st_size)
    require(sum(f.stat().st_size for f in files) <= MAX_TOTAL, "Uncompressed distribution exceeds 512 MiB")
    platform_checks(folder, sha)


def manifest_content(folder: Path) -> str:
    return "".join(f"{digest(folder / name)}  {name}\n" for name in sorted(FILES))


def stage(folder: Path, sha: str) -> None:
    existing = (folder / MANIFEST).exists()
    inspect(folder, sha, existing)
    data = manifest_content(folder)
    if existing:
        require((folder / MANIFEST).read_text("ascii") == data, "Refusing to bless a modified staged payload")
    else:
        (folder / MANIFEST).write_bytes(data.encode("ascii"))


def verify(folder: Path, sha: str) -> None:
    inspect(folder, sha, True)
    require((folder / MANIFEST).read_bytes() == manifest_content(folder).encode("ascii"),
            "SHA256SUMS.txt does not match the payload")


def extract(archive: Path, dest: Path, sha: str) -> None:
    # Only a fresh destination; a previous installation or save directory cannot be overwritten.
    source_arg(sha)
    require(not os.path.lexists(dest), f"Destination already exists: {dest}")
    require(archive.stat().st_size <= MAX_TOTAL + MAX_SMALL, "Archive exceeds distribution size limit")
    with tempfile.TemporaryDirectory(prefix=".ghatline-stage-", dir=dest.parent) as staging:
        output = Path(staging) / "candidate"
        output.mkdir()
        with ZipFile(archive) as z:
            entries = z.infolist()
            check_names([i.filename for i in entries], FILES | {MANIFEST})
            require(sum(i.file_size for i in entries) <= MAX_TOTAL, "Uncompressed distribution exceeds budget")
            for i in entries:
                # Fixed flat names; reject links, unexpected types and Windows reparse points too.
                size_ok(i.filename, i.file_size)
                kind = stat.S_IFMT(i.external_attr >> 16)
                require(kind in (0, stat.S_IFREG) and not (i.external_attr & 0x400)
                        and not (i.flag_bits & 1), f"Unexpected entry type: {i.filename}")
                with z.open(i) as src, (output / i.filename).open("xb") as dst:
                    shutil.copyfileobj(src, dst, CHUNK)
        verify(output, sha)
        output.rename(dest)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    subs = p.add_subparsers(dest="op", required=True)
    for command in ("stage", "verify", "extract"):
        c = subs.add_parser(command)
        c.add_argument("path", type=Path)
        if command == "extract":
            c.add_argument("destination", type=Path)
        c.add_argument("--source", required=True, type=source_arg)
    a = p.parse_args()
    if a.op == "stage":
        stage(a.path, a.source)
    elif a.op == "verify":
        verify(a.path, a.source)
    else:
        extract(a.path, a.destination, a.source)
    print(f"GHATLINE_M14_PACKAGE_OK {a.op} {a.source}")


if __name__ == "__main__":
    main()
