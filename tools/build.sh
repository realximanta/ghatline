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
# Review imported art and shader sources individually; never whitelist all PNGs.
# The older game code/scenes keep their original allowed file types.
while IFS= read -r -d '' file; do
  case "$file" in
    game/visual/ground_material.gd|game/visual/alpine_trees.gd|game/visual/alpine_houses.gd|game/visual/ground.gdshader|\
    game/visual/ground_material.gd.uid|game/visual/alpine_trees.gd.uid|game/visual/alpine_houses.gd.uid|game/visual/ground.gdshader.uid|\
    game/visual/surface_tile.png|game/visual/surface_tile.png.import|\
    game/visual/alpine_cirrus.png|game/visual/alpine_cirrus.png.import|game/visual/source/bake_cirrus.py) ;;
    game/android_icon.svg|game/android_icon.svg.import|\
    game/visual/android_m4_lacquer.gdshader|game/visual/android_m4_lacquer.gdshader.uid|\
    game/visual/mobile/alpine_day_sky.gdshader|game/visual/mobile/alpine_day_sky.gdshader.uid|\
    game/visual/mobile/alpine_day_sky.jpg|game/visual/mobile/alpine_day_sky.jpg.import|\
    game/visual/m4/asphalt_01.jpg|game/visual/m4/asphalt_01.jpg.import|\
    game/visual/m4/rock_face_03.jpg|game/visual/m4/rock_face_03.jpg.import|\
    game/audio/m4/idle.wav|game/audio/m4/idle.wav.import|\
    game/audio/m4/under_load.wav|game/audio/m4/under_load.wav.import|\
    game/audio/m4/tyre_scrub.wav|game/audio/m4/tyre_scrub.wav.import) ;;
    game/visual/*) echo "Unreviewed M6.1 visual asset: $file" >&2; exit 1 ;;
    *.gd|*.uid|*.tscn|game/project.godot|game/export_presets.cfg) ;;
    *) echo "Unreviewed game file: $file" >&2; exit 1 ;;
  esac
done < <(find game -path '*/.godot' -prune -o -type f -print0)
python3 tools/m61_surface_tile.py --check
for file in LICENSE.txt COPYRIGHT.txt AUTHORS.md; do
  curl -fsSL --retry 3 "https://raw.githubusercontent.com/godotengine/godot/4.8-stable/$file" -o "out/$file"
  test -s "out/$file"
done
cp tools/PLAY.txt ASSETS.md out/
{
  printf 'GHATLINE M14 • Windows x64 playtest candidate (not a release)\n'
  printf 'Source commit: %s\n' "$(git rev-parse HEAD)"
  printf 'Godot: %s • Compatibility renderer\n' "$(godot --version)"
  printf 'Hardware acceptance is pending. Test at 1280x720 on the target PC.\n'
} > out/CANDIDATE.txt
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
timeout 120 godot --headless --path game --script ../tools/m61_geometry.gd 2>&1 | tee m61-geometry.log
grep -Fxq GHATLINE_M61_GEOMETRY_PASS m61-geometry.log
timeout 90 godot --headless --path game --script ../tools/m61_capture.gd -- --validate-scenes-only 2>&1 | tee m61-scenes.log
grep -Fxq 'GHATLINE_M61_SHOTS_VALID 4' m61-scenes.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m61-{geometry,scenes}.log; then exit 1; fi
for suite in m7_powertrain_test m7_tyres_test m7_offroad_test m7_scene; do
  timeout 90 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
grep -Fxq GHATLINE_M7_SCENE_PASS m7_scene.log
for suite in m8_walk_test m8_passengers_test m8_scene; do
  timeout 90 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
grep -Fxq GHATLINE_M8_SCENE_PASS m8_scene.log
for suite in m9_dynamics_test m9_identity_test m9_scene; do
  timeout 120 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
grep -Fxq GHATLINE_M9_SCENE_PASS m9_scene.log
for suite in m91_hatch_test m91_suv_test m91_wheel_test m91_cockpit_test m91_finish_test; do
  timeout 90 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
grep -Eq '^M91_HATCH [0-9]+ checks; 0 failures$' m91_hatch_test.log
grep -Eq '^M91_SUV [0-9]+ checks; 0 failures$' m91_suv_test.log
grep -Eq '^M91_WHEELS [0-9]+ checks; 0 failures$' m91_wheel_test.log
grep -Eq '^M91_COCKPIT [0-9]+ checks; 0 failures$' m91_cockpit_test.log
grep -Fxq GHATLINE_M91_FINISH_PASS m91_finish_test.log
timeout 120 godot --headless --path game --script ../tools/m91_scene.gd 2>&1 | tee m91-scene.log
grep -Fxq GHATLINE_M91_SCENE_PASS m91-scene.log
timeout 120 godot --headless --path game --script ../tools/m91_capture.gd -- --validate-scenes-only 2>&1 | tee m91-capture.log
grep -Fxq 'GHATLINE_M91_SHOTS_VALID 8' m91-capture.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m91-{scene,capture}.log; then exit 1; fi
for suite in m10_objectives_test m10_career_test m10_school_test m10_scene; do
  timeout 120 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
for kind in OBJECTIVES CAREER SCHOOL SCENE; do
  suite="m10_${kind,,}"
  [[ "$kind" == SCENE ]] || suite+="_test"
  grep -Fxq "GHATLINE_M10_${kind}_PASS" "$suite.log"
done
for suite in m11_regions_test m11_facilities_test m11_stream_test m11_scene; do
  timeout 200 godot --headless --path game --script "../tools/$suite.gd" 2>&1 | tee "$suite.log"
  if grep -Eq '^(SCRIPT ERROR|ERROR):' "$suite.log"; then exit 1; fi
done
for kind in REGIONS FACILITIES STREAM SCENE; do
  suite="m11_${kind,,}"
  [[ "$kind" == SCENE ]] || suite+="_test"
  grep -Fxq "GHATLINE_M11_${kind}_PASS" "$suite.log"
done
timeout 90 godot --headless --path game --script ../tools/m11_capture.gd -- --validate-scenes-only 2>&1 | tee m11-capture.log
grep -Fxq 'GHATLINE_M11_SHOTS_VALID 4' m11-capture.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m11-capture.log; then exit 1; fi
timeout 120 godot --headless --path game --script ../tools/m111_world_test.gd 2>&1 | tee m111-world.log
grep -Fxq 'GHATLINE_M111_WORLD_PASS' m111-world.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m111-world.log; then exit 1; fi
timeout 120 godot --headless --path game --script ../tools/m111_weather_material_test.gd 2>&1 | tee m111-weather-material.log
grep -Fxq 'GHATLINE_M111_WEATHER_MATERIAL_PASS' m111-weather-material.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m111-weather-material.log; then exit 1; fi
timeout 120 godot --headless --path game --script ../tools/m111_landscape_test.gd 2>&1 | tee m111-landscape.log
grep -Eq '^M111_LANDSCAPE_CHECKS [0-9]+ failed=0$' m111-landscape.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m111-landscape.log; then exit 1; fi
timeout 120 godot --headless --path game --script ../tools/m111_local_art_test.gd 2>&1 | tee m111-local-art.log
grep -Fxq 'GHATLINE_M111_LOCAL_ART_PASS' m111-local-art.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m111-local-art.log; then exit 1; fi
timeout 120 godot --headless --path game --script ../tools/m111_lighting_test.gd 2>&1 | tee m111-lighting.log
grep -Fxq 'GHATLINE_M111_LIGHTING_PASS' m111-lighting.log
timeout 120 godot --headless --path game --script ../tools/m111_capture.gd -- --validate-scenes-only 2>&1 | tee m111-shots.log
grep -Fxq 'GHATLINE_M111_SHOTS_VALID 6' m111-shots.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m111-{lighting,shots}.log; then exit 1; fi
timeout 90 godot --headless --path game --script ../tools/m12_feedback_test.gd 2>&1 | tee m12-feedback.log
grep -Fxq 'GHATLINE_M12_FEEDBACK_PASS 95' m12-feedback.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m12-feedback.log; then exit 1; fi
timeout 90 godot --headless --path game --script ../tools/m12_controls_test.gd 2>&1 | tee m12_controls_test.log
grep -Fxq 'GHATLINE_M12_CONTROLS_PASS' m12_controls_test.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m12_controls_test.log; then exit 1; fi
timeout 150 godot --headless --path game --script ../tools/m13_perf_test.gd 2>&1 | tee m13_perf_test.log
grep -Fxq 'GHATLINE_M13_PERF_PASS' m13_perf_test.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m13_perf_test.log; then exit 1; fi
timeout 150 godot --headless --path game --script ../tools/m13_qa_recovery.gd 2>&1 | tee m13_qa_recovery.log
grep -Fxq 'GHATLINE_M13_QA_RECOVERY_PASS' m13_qa_recovery.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m13_qa_recovery.log; then exit 1; fi
timeout 230 godot --headless --path game --script ../tools/m13_qa_soak.gd 2>&1 | tee m13_qa_soak.log
grep -Fxq 'GHATLINE_M13_QA_SOAK_PASS' m13_qa_soak.log
if grep -Eq '^(SCRIPT ERROR|ERROR):' m13_qa_soak.log; then exit 1; fi
timeout 30 godot --headless --path game --fixed-fps 60 -- --smoke | tee smoke.log
grep GHATLINE_SMOKE smoke.log
godot --headless --path game --export-release 'Windows Desktop'
test -s out/Ghatline.exe && test -s out/Ghatline.pck
