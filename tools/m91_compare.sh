#!/usr/bin/env bash
# Build M9.1 before/after evidence. No network access, installation or publication.
set -euo pipefail
export LC_ALL=C
if [[ $# != 4 ]]; then echo "Usage: $0 M9_CHECKOUT CANDIDATE_CHECKOUT OUTPUT GODOT" >&2; exit 2; fi
base=$(realpath "$1"); candidate=$(realpath "$2"); gd=$(realpath "$4")
mkdir -p "$3"; out=$(realpath "$3"); tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
expected=33ecc027f69087251241eb3aef3684897e235635
[[ $(git -C "$base" rev-parse HEAD) == "$expected" ]] || { echo "M9 baseline SHA mismatch"; exit 1; }
if [[ -n "${GITHUB_SHA:-}" ]]; then
  [[ $(git -C "$candidate" rev-parse HEAD) == "$GITHUB_SHA" ]] || { echo "Candidate CI SHA mismatch"; exit 1; }
fi
harness="$candidate/tools/m91_capture.gd"
for label in before after; do
  repo="$base"; [[ "$label" != after ]] || repo="$candidate"
  dst="$out/$label"; mkdir -p "$dst"
  export XDG_DATA_HOME="$tmp/$label/data" XDG_CACHE_HOME="$tmp/$label/cache" XDG_CONFIG_HOME="$tmp/$label/config"
  timeout 90 "$gd" --headless --path "$repo/game" --import >"$dst/import.log" 2>&1
  export GHATLINE_M91_CAPTURE_DIR="$dst"
  LIBGL_ALWAYS_SOFTWARE=1 timeout 220 xvfb-run -a -s '-screen 0 1280x720x24' "$gd" \
    --path "$repo/game" --rendering-method gl_compatibility --audio-driver Dummy \
    --resolution 1280x720 --fixed-fps 60 --script "$harness" 2>&1 | tee "$dst/capture.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$dst"/{import,capture}.log; then exit 1; fi
  grep -Fxq 'GHATLINE_M91_CAPTURE_OK 8' "$dst/capture.log"
  git -C "$repo" rev-parse HEAD > "$dst/source-commit.txt"
done
python3 - "$out" <<'PY'
import json, sys
from pathlib import Path
out=Path(sys.argv[1]); a,b=[json.loads((out/label/"capture.json").read_text()) for label in ("before","after")]
for key in ("resolution","road_station_m","hour","weather","traffic","hud","renderer","adapter","shots"):
    if a[key]!=b[key]: raise SystemExit(f"Different before/after {key}")
names={f"{v}-{view}.png" for v in ("kaveri","nilgiri","satpura","konkan") for view in ("driver-eye","front-three-quarter")}
if {s["file"] for s in a["shots"]}!=names or len(a["shots"])!=8: raise SystemExit("Missing or duplicated camera")
for m in (a,b):
    if set(m["car_coverage"])!=names or not all(0.045<=x<=0.94 for x in m["car_coverage"].values()): raise SystemExit("Missing vehicle coverage")
PY
timeout 60 "$gd" --headless --path "$candidate/game" --script "$candidate/tools/m91_pairs.gd" -- "$out" 2>&1 | tee "$out/pairs.log"
if grep -Eq '^(SCRIPT ERROR|ERROR):' "$out/pairs.log"; then exit 1; fi
grep -Fxq 'GHATLINE_M91_PAIRS_OK 8' "$out/pairs.log"
printf '%s\n' "M9 baseline versus M9.1 candidate, frozen Val Sera road at 14:00." \
 "Each PNG is an actual 1280x720 Compatibility/Mesa frame. Compare the same filename under before/ and after/." \
 "Cockpit overlay hidden only for the camera comparison; the playable HUD has not been removed." \
 "Not a physical Windows, HD 4600 or frame-rate measurement; hardware approval remains outstanding." > "$out/README.txt"
echo GHATLINE_M91_COMPARE_PASS
