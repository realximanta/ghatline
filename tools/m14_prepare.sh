#!/usr/bin/env bash
# Run AFTER exporting the game and staging its matching M12 native wheel helper.
set -euo pipefail
source_sha="$(git rev-parse HEAD)"
test "${GITHUB_SHA:-$source_sha}" = "$source_sha"
cp docs/release/{M14-WINDOWS,THIRD-PARTY}.md out/
printf '%s\n' \
 'GHATLINE M14 - Windows x64 offline playtest candidate (not a release)' \
 "Source commit: $source_sha" \
 'Engine: Godot 4.8 stable; Compatibility renderer.' \
 'Extract ALL files into a fresh folder and run Ghatline.exe. See M14-WINDOWS.md.' \
 'The manifest checks integrity, not developer identity or hardware acceptance.' > out/CANDIDATE.txt
python3 -B tools/m14_package_test.py
python3 -B tools/m14_audit_test.py
python3 tools/m14_audit.py --package-dir out
python3 tools/m14_package.py stage out --source "$source_sha"
python3 tools/m14_package.py verify out --source "$source_sha"
