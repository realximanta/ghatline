#!/usr/bin/env bash
set -euo pipefail
base=https://github.com/godotengine/godot-builds/releases/download/4.8-stable
cache="$HOME/.cache/ghatline"
mkdir -p "$cache" out
(
  cd "$cache"
  if ! test -f installed; then
    curl -fsSL --retry 3 "$base/SHA512-SUMS.txt" -o sums
    for file in Godot_v4.8-stable_{linux.x86_64.zip,export_templates.tpz}; do
      curl -fsSL --retry 3 "$base/$file" -o "$file"
      grep -F "$file" sums | sha512sum -c -
    done
    unzip -oq Godot_v4.8-stable_linux.x86_64.zip
    mv Godot_v4.8-stable_linux.x86_64 godot
    chmod +x godot
    unzip -oq Godot_v4.8-stable_export_templates.tpz 'templates/windows*'
    rm Godot_v4.8-stable_{linux.x86_64.zip,export_templates.tpz}
    touch installed
  fi
)
dest="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$dest"
cp "$cache"/templates/windows* "$dest/"
export PATH="$cache:$PATH"
godot --version | grep '^4.8.stable'
test -s ASSETS.md
# Reject new assets or extensions until reviewed and added to the allowlist.
test -z "$(find game -type f ! -path '*/.godot/*' ! -name '*.gd' ! -name '*.uid' ! -name '*.tscn' ! -name project.godot ! -name export_presets.cfg)"
for file in LICENSE.txt COPYRIGHT.txt AUTHORS.md; do
  curl -fsSL --retry 3 "https://raw.githubusercontent.com/godotengine/godot/4.8-stable/$file" -o "out/$file"
  test -s "out/$file"
done
cp tools/PLAY.txt out/
godot --headless --path game --import
timeout 30 godot --headless --path game -s check.gd
timeout 30 godot --headless --path game -s ../tools/session.gd
timeout 30 godot --headless --path game -s ../tools/cockpit.gd
timeout 30 godot --headless --path game -s ../tools/world.gd
timeout 45 godot --headless --path game -s ../tools/streaming.gd
timeout 90 godot --headless --path game -s ../tools/lap.gd
# Godot can still exit zero after a script parse/runtime error. Require each
# runner to finish cleanly and the actual scene to reach its end-to-end marker.
for suite in tests/speed_limits_test.gd ../tools/{junctions_test,traffic_test,signs,enforcement_test,merge_watch_test,m5}.gd; do
  log="m5-$(basename "$suite" .gd).log"
  timeout 90 godot --headless --path game -s "$suite" 2>&1 | tee "$log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$log"; then exit 1; fi
done
grep -qx GHATLINE_M5_SCENE_PASS m5-m5.log
for suite in weather_model_test weather_grip_test weather_sky_test precipitation_test weather_audio_test m6; do
  log="m6-${suite}.log"
  timeout 90 godot --headless --path game -s "../tools/${suite}.gd" 2>&1 | tee "$log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$log"; then exit 1; fi
done
grep -qx GHATLINE_M6_SCENE_PASS m6-m6.log
timeout 30 godot --headless --path game --fixed-fps 60 -- --smoke | tee smoke.log
grep GHATLINE_SMOKE smoke.log
godot --headless --path game --export-release 'Windows Desktop'
test -s out/Ghatline.exe && test -s out/Ghatline.pck
