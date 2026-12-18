extends SceneTree
## godot --headless --path game --script ../tools/weather_model_test.gd
const Weather := preload("res://weather.gd")
var checks := 0
var failures := 0

func test(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	var w := Weather.new()
	test(w.preset == "Clear" and w.hour == 14.0 and w.day_length_s == 1440.0, "default clear afternoon; twenty-four minute day")
	w.set_hour(12.0)
	var clear_range := w.visibility_m
	test(w.daylight == 1.0 and clear_range == 420.0, "clear noon")
	w.set_hour(0.0)
	test(w.daylight == 0.0 and w.visibility_m < clear_range, "bounded lit range at midnight")
	w.set_hour(-0.5)
	test(w.status_text() == "23:30  Clear", "negative hour wraps and clock formats")
	w.tick(60.0)
	test(is_equal_approx(w.hour, 0.5), "midnight crossing")
	w.set_hour(5.5)
	var dawn := w.daylight
	w.set_hour(6.0)
	test(w.daylight > dawn and w.daylight < 1.0, "continuous dawn")
	var old := w.snapshot()
	w.tick(-1.0)
	w.tick(INF)
	w.set_hour(NAN)
	test(old == w.snapshot() and not w.set_preset("lightning"), "invalid input does not corrupt state")
	w.set_day_length(120.0)
	w.tick(30.0)
	test(is_equal_approx(w.hour, 12.0), "configurable day length")
	w.set_day_length(0.0)
	w.set_preset("Rain")
	test(w.rain == 0 and w.wetness == 0, "live preset starts without a pop")
	w.tick(4.0)
	test(w.rain > w.wetness and w.wetness > 0 and w.hour == 12.0, "rain moves before road water; frozen clock")
	w.set_preset("heavy_rain", true)
	var storm_range := w.visibility_m
	test(w.condition == "Heavy Rain" and w.rain == 1, "scenario can start fully stormy")
	w.set_preset("Rain", true)
	test(storm_range < w.visibility_m and w.visibility_m < clear_range, "rain intensity affects visibility")
	w.set_preset("clear")
	w.tick(20.0)
	test(w.rain < 0.01 and w.wetness > 0.5, "wet roads persist after the shower")
	w.tick(600.0)
	test(w.wetness < 0.001, "clear weather eventually dries roads")
	w.set_preset("Fog", true)
	test(w.visibility_m < storm_range and w.fog == 1.0, "fog visibility")
	w.set_preset("Snow")
	w.tick(5.0)
	test(w.snow > w.snow_cover and w.snow_cover > 0, "fresh flakes precede deep snow")
	w.tick(400.0)
	test(w.snow_cover > 0.90 and w.temperature_c < 0, "cold and settled snow")
	w.set_preset("Clear")
	w.tick(20.0)
	test(w.snow < 0.01 and w.snow_cover > 0.5, "snow lingers on the road")
	var a := Weather.new()
	var b := Weather.new()
	a.set_preset("auto", true)
	b.set_preset("Auto", true)
	a.tick(90.0)
	test(a.condition == "Cloudy" and a.cloud < 0.11, "forecast boundary changes target not current weather")
	a.tick(431.25)
	for _i in range(2085):
		b.tick(0.25)
	var asnap := a.snapshot()
	var bsnap := b.snapshot()
	for key in asnap:
		if typeof(asnap[key]) == TYPE_FLOAT:
			test(absf(asnap[key] - bsnap[key]) < 0.000001, "partition independence: " + key)
		else:
			test(asnap[key] == bsnap[key], "same forecast: " + key)
	for kind: String in Weather.PRESETS:
		w.set_preset(kind, true)
		for key in ["daylight", "cloud", "wind", "rain", "fog", "snow", "wetness", "snow_cover"]:
			var n: float = w.snapshot()[key]
			test(is_finite(n) and n >= 0.0 and n <= 1.0, "normalized " + kind + ": " + key)
	print("WEATHER_MODEL_", "PASS" if failures == 0 else "FAIL", " ", checks - failures, "/", checks)
	quit(0 if failures == 0 else 1)
