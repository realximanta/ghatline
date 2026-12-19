#!/usr/bin/env bash
# Build M11.1 before/after evidence. No network access, installation or publication.
set -euo pipefail
export LC_ALL=C
if [[ $# != 4 ]]; then echo "Usage: $0 M11_CHECKOUT CANDIDATE_CHECKOUT OUTPUT GODOT" >&2; exit 2; fi
base=$(realpath "$1"); candidate=$(realpath "$2"); gd=$(realpath "$4")
mkdir -p "$3"; out=$(realpath "$3"); tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
expected=29560aa855f8f409226aef20ee4da3d701e5cd81
[[ $(git -C "$base" rev-parse HEAD) == "$expected" ]] || { echo "M11 baseline SHA mismatch"; exit 1; }
if [[ -n "${GITHUB_SHA:-}" ]]; then
  [[ $(git -C "$candidate" rev-parse HEAD) == "$GITHUB_SHA" ]] || { echo "Candidate CI SHA mismatch"; exit 1; }
fi
harness="$candidate/tools/m111_capture.gd"
for label in before after; do
  repo="$base"; [[ "$label" != after ]] || repo="$candidate"
  dst="$out/$label"; mkdir -p "$dst"
  export XDG_DATA_HOME="$tmp/$label/data" XDG_CACHE_HOME="$tmp/$label/cache" XDG_CONFIG_HOME="$tmp/$label/config"
  timeout 90 "$gd" --headless --path "$repo/game" --import >"$dst/import.log" 2>&1
  LIBGL_ALWAYS_SOFTWARE=1 timeout 250 xvfb-run -a -s '-screen 0 1280x720x24' "$gd" \
    --path "$repo/game" --rendering-method gl_compatibility --audio-driver Dummy \
    --resolution 1280x720 --fixed-fps 60 --script "$harness" -- "$dst" 2>&1 | tee "$dst/capture.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$dst"/{import,capture}.log; then exit 1; fi
  grep -Fxq 'GHATLINE_M111_CAPTURE_OK 6' "$dst/capture.log"
  git -C "$repo" rev-parse HEAD > "$dst/source-commit.txt"
done
python3 - "$out" <<'PY'
import json, sys
from pathlib import Path
out=Path(sys.argv[1]); a,b=[json.loads((out/label/"capture.json").read_text()) for label in ("before","after")]
for key in ("dimensions","traffic","hud","fov","near","far","method","adapter","shots"):
    if a[key]!=b[key]: raise SystemExit(f"Different before/after {key}")
expected={"val-sera-hamlet-day.png","lago-bruma-dam-day.png","lago-bruma-hamlet-rain.png",
          "lago-bruma-shore-dusk.png","col-vetro-ridge-day.png","col-vetro-lookout-snow.png"}
shots=a["shots"]
if {s["file"] for s in shots}!=expected or len(shots)!=6: raise SystemExit("Missing or duplicate shot")
if a["dimensions"]!=[1280,720] or a["method"]!="gl_compatibility": raise SystemExit("Invalid renderer or size")
if not any(s["rain_instances"]>0 for s in shots) or not any(s["snow_instances"]>0 for s in shots):
    raise SystemExit("Missing actual precipitation layers")
PY
timeout 60 "$gd" --headless --path "$candidate/game" --script "$candidate/tools/m111_pairs.gd" -- "$out" 2>&1 | tee "$out/pairs.log"
if grep -Eq '^(SCRIPT ERROR|ERROR):' "$out/pairs.log"; then exit 1; fi
grep -Fxq 'GHATLINE_M111_PAIRS_OK 6' "$out/pairs.log"
printf '%s\n' "M11 baseline versus M11.1 candidate: left column BEFORE / right column AFTER in comparison-sheet.png." \
 "Rows: Val Sera village/day, Lago Bruma dam/day, hamlet/rain, lake/dusk, Col Vetro ridge/day, lookout/snow." \
 "Full 1280x720 Compatibility/Mesa frames are under before/ and after/. The harness locked weather, camera and traffic." \
 "Regional scenery only: no car, HUD or traffic in these shots. Not hardware FPS or live playtest evidence." > "$out/README.txt"
echo GHATLINE_M111_COMPARE_PASS
