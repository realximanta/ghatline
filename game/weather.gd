extends RefCounted
## Deterministic local Alpine weather. Advance in simulation time only (never wall/render time).
## Call tick() once per driving physics tick. No node, OS clock, RNG, or resources.
const PRESETS := ["Auto", "Clear", "Cloudy", "Rain", "Heavy Rain", "Fog", "Snow"]
# rain, fog, snow, cloud, wind, settled road water, snow cover, air-temperature offset °C
const PROFILES := {
	"Clear": [0.0, 0.0, 0.0, 0.10, 0.12, 0.0, 0.0, 0.0],
	"Cloudy": [0.0, 0.04, 0.0, 0.75, 0.30, 0.0, 0.0, -1.5],
	"Rain": [0.65, 0.12, 0.0, 0.83, 0.48, 0.84, 0.0, -4.0],
	"Heavy Rain": [1.0, 0.34, 0.0, 1.0, 0.85, 1.0, 0.0, -6.5],
	"Fog": [0.0, 1.0, 0.0, 0.70, 0.08, 0.16, 0.0, -3.0],
	"Snow": [0.0, 0.18, 0.90, 0.92, 0.56, 0.18, 0.92, -14.0]
}
# Repeatable changing local forecast; no network, and no instantaneous jumps at boundaries.
const FORECAST := ["Clear", "Cloudy", "Rain", "Heavy Rain", "Fog", "Snow", "Cloudy"]
const FORECAST_STEP_S := 90.0
const DEFAULT_DAY_S := 1440.0
var hour := 14.0
var day_length_s := DEFAULT_DAY_S
var preset := "Clear"
var condition := "Clear"
var rain := 0.0
var fog := 0.0
var snow := 0.0
var cloud := 0.1
var wind := 0.12
var wetness := 0.0
var snow_cover := 0.0
var daylight := 1.0
var visibility_m := 420.0
var temperature_c := 13.0
var _thermal_offset := 0.0
var _forecast_i := 0
var _forecast_left := FORECAST_STEP_S
var _target: Array = PROFILES["Clear"]

func _init() -> void:
	_refresh()

## An immediate preset is a scenario starting condition. In play use immediate=false
## so the atmosphere changes over seconds and a previously wet road dries more slowly.
func set_preset(name: String, immediate := false) -> bool:
	var selected := ""
	var key := name.strip_edges().replace("_", " ").to_lower()
	for label: String in PRESETS:
		if label.to_lower() == key:
			selected = label
			break
	if selected.is_empty():
		return false
	if selected == "Auto":
		if preset != selected or immediate:
			_forecast_i = 0
			_forecast_left = FORECAST_STEP_S
		condition = FORECAST[_forecast_i]
	else:
		condition = selected
	preset = selected
	_target = PROFILES[condition]
	if immediate:
		rain = _target[0]
		fog = _target[1]
		snow = _target[2]
		cloud = _target[3]
		wind = _target[4]
		wetness = _target[5]
		snow_cover = _target[6]
		_thermal_offset = _target[7]
	_refresh()
	return true

func set_hour(value: float) -> void:
	if is_finite(value):
		hour = fposmod(value, 24.0)
		_refresh()

## Zero freezes the clock but not the weather. Positive lengths are seconds per simulated day.
func set_day_length(seconds: float) -> void:
	if is_finite(seconds) and seconds >= 0.0:
		day_length_s = clampf(seconds, 60.0, 86400.0) if seconds > 0.0 else 0.0

func tick(dt: float) -> void:
	if dt <= 0.0 or not is_finite(dt):
		return
	if day_length_s > 0.0:
		hour = fposmod(hour + 24.0 * dt / day_length_s, 24.0)
	if preset != "Auto":
		_advance(dt)
	else:
		var remaining := dt
		while remaining > 0.00000001:
			var take := minf(remaining, _forecast_left)
			_advance(take)
			remaining -= take
			_forecast_left -= take
			if _forecast_left < 0.00000001:
				_forecast_i = (_forecast_i + 1) % FORECAST.size()
				_forecast_left = FORECAST_STEP_S
				condition = FORECAST[_forecast_i]
				_target = PROFILES[condition]
	_refresh()

func _advance(dt: float) -> void:
	var atmosphere := 1.0 - exp(-dt / 4.0)
	rain = lerpf(rain, _target[0], atmosphere)
	fog = lerpf(fog, _target[1], atmosphere)
	snow = lerpf(snow, _target[2], atmosphere)
	cloud = lerpf(cloud, _target[3], atmosphere)
	wind = lerpf(wind, _target[4], atmosphere)
	wetness = lerpf(wetness, _target[5], 1.0 - exp(-dt / (22.0 if _target[5] > wetness else 75.0)))
	snow_cover = lerpf(snow_cover, _target[6], 1.0 - exp(-dt / (36.0 if _target[6] > snow_cover else 115.0)))
	_thermal_offset = lerpf(_thermal_offset, _target[7], 1.0 - exp(-dt / 18.0))

func _refresh() -> void:
	# Solar elevation for gameplay (not an astronomical ephemeris); twilight spans ~1.5 h.
	var sun := sin(TAU * (hour - 6.0) / 24.0)
	daylight = smoothstep(-0.18, 0.24, sun)
	var air_range := 420.0 / (1.0 + fog * 7.65 + rain * 0.70 + snow * 2.2)
	visibility_m = clampf(air_range * lerpf(0.34, 1.0, daylight), 26.0, 420.0)
	temperature_c = 6.0 + 7.0 * sin(TAU * (hour - 8.0) / 24.0) + _thermal_offset

func status_text() -> String:
	var mins := floori(hour * 60.0 + 0.000001) % 1440
	return "%02d:%02d  %s" % [floori(mins / 60.0), mins % 60, condition]

## Allocate snapshots for presentation when needed; tight physics loops can read the properties directly.
func snapshot() -> Dictionary:
	return {"hour":hour, "daylight":daylight, "rain":rain, "fog":fog, "snow":snow,
		"cloud":cloud, "wind":wind, "wetness":wetness, "snow_cover":snow_cover,
		"visibility_m":visibility_m, "temperature_c":temperature_c, "preset":preset, "condition":condition}
