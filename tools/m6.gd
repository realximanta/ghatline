extends SceneTree
## Player-facing M6 acceptance. Drive the shipped menu and scene, not mocked weather.
const DT := 1.0/60.0
const Car := preload("res://kaveri.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("PASS M6 ", what)
	else:
		failures += 1
		push_error("M6: " + what)

func step(scene, frames: int) -> void:
	for i in frames:
		scene._physics_process(DT)
		scene._process(DT)

func select(control: OptionButton, which: int) -> void:
	control.select(which)
	control.item_selected.emit(which)

func scenario(scene, weather_id: int, hour_id: int = 1, clock_id: int = 3) -> void:
	if scene.driving:
		scene.handle(KEY_ESCAPE)
	select(scene.menu.weather_preset, weather_id)
	select(scene.menu.time_of_day, hour_id)
	select(scene.menu.day_length, clock_id)
	scene.menu.launch.pressed.emit()
	step(scene, 12)

func hud_shows(scene, text: String) -> bool:
	for label in scene.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text.to_lower().contains(text.to_lower()):
			return true
	return false

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func stopping_distance(scene) -> float:
	# Same entry speed, gear, wheel speed and station. Actual remapped brake key
	# runs the normal input, tyre, transmission, and route solver each tick.
	scene.handle(KEY_R)
	scene.place(100.0)
	scene.sim.select(0)
	scene.sim.speed = 12.0
	scene.sim.omega.fill(scene.sim.speed / Car.RADIUS)
	var from: Vector3 = scene.sim.position
	var brake_key: Key = scene.action_keys[1]
	key(brake_key, true)
	var travelled := INF
	for i in 720:
		step(scene, 1)
		if absf(scene.sim.speed) < 0.05:
			travelled = from.distance_to(scene.sim.position)
			break
	key(brake_key, false)
	return travelled

func run() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	var menu = scene.menu
	check(menu.is_visible_in_tree() and not scene.driving, "cold boot starts in menu")
	check(menu.weather_preset.is_visible_in_tree() and menu.time_of_day.is_visible_in_tree() and menu.day_length.is_visible_in_tree(), "weather, time and cycle options available before driving")
	select(menu.traffic_density, 1)
	menu.weather_effects.button_pressed = true
	scenario(scene, 0)
	var env: Environment = scene.find_children("*", "WorldEnvironment", true, false)[0].environment
	var sun: DirectionalLight3D = scene.find_children("*", "DirectionalLight3D", true, false)[0]
	var clear_range: float = scene.weather.visibility_m
	var clear_fog: float = env.fog_density
	var noon_energy := sun.light_energy
	var noon_sky: Color = env.sky.sky_material.sky_top_color
	scene.place(100.0)
	step(scene, 1)
	var legal: int = scene.limit_state.limit
	var npc_dry: float = scene._traffic_safe_limit(100.0, 1)
	check(scene.driving and not menu.visible and hud_shows(scene,"Clear"), "Start opens playable clear-weather HUD")
	check(hud_shows(scene, "12:00"), "HUD shows selected local time")
	check(not scene.precipitation.rain_batch.visible and not scene.precipitation.snow_batch.visible, "clear produces no precipitation draws")
	var dry := stopping_distance(scene)
	var dry_grip: float = scene.sim.grip
	scenario(scene, 1)
	check(hud_shows(scene, "Rain") and scene.precipitation.rain_batch.is_visible_in_tree() and scene.precipitation.rain_batch.multimesh.visible_instance_count > 0, "Rain reaches HUD and the live rain draw batch")
	check(scene.weather_audio.gains.y > 0.0, "driving scene mixes in rain ambience")
	var wet := stopping_distance(scene)
	var wet_grip: float = scene.sim.grip
	scenario(scene, 2)
	var heavy_count: int = scene.precipitation.rain_batch.multimesh.visible_instance_count
	check(heavy_count > 0 and heavy_count <= scene.precipitation.RAIN_CAP and hud_shows(scene,"Heavy Rain"), "heavy rain uses the capped pool and matching HUD")
	scenario(scene, 3)
	check(scene.weather.visibility_m < 0.5*clear_range and env.fog_enabled and env.fog_density > clear_fog, "fog shortens sight distance in the bound world environment")
	scene.place(100.0)
	step(scene, 1)
	check(scene._traffic_safe_limit(100.0,1) < npc_dry and scene.limit_state.limit == legal, "visibility reduces traffic advisory without changing posted limit")
	scenario(scene, 4, 3)
	check(hud_shows(scene,"Snow") and hud_shows(scene,"00:00") and scene.weather.temperature_c < 0, "midnight snow is cold and shown in the HUD")
	check(sun.light_energy < noon_energy and env.sky.sky_material.sky_top_color != noon_sky, "actual directional light and procedural sky change at night")
	check(scene.precipitation.snow_batch.is_visible_in_tree() and scene.precipitation.snow_batch.multimesh.visible_instance_count > 0 and not scene.precipitation.rain_batch.visible, "snow replaces rain in live draw batches")
	check(scene.weather_audio.gains.z > 0.0, "driving scene mixes in snow ambience")
	scene.handle(KEY_ESCAPE)
	step(scene, 6)
	check(not scene.precipitation.snow_batch.visible and scene.weather_audio.gains == Vector3.ZERO, "pause stops active snow draw and ambience")
	menu.weather_effects.button_pressed = false
	menu.launch.pressed.emit()
	step(scene, 12)
	check(not scene.precipitation.snow_batch.visible and scene.weather.snow_cover > 0.5 and scene.weather_audio.gains.z > 0.0, "particle opt-out leaves weather physics and audio intact")
	scene.handle(KEY_ESCAPE)
	menu.weather_effects.button_pressed = true
	menu.launch.pressed.emit()
	step(scene, 12)
	check(scene.precipitation.snow_batch.visible, "re-enabling particles restores snowfall")
	var outdoor_snow: float = scene.weather_audio.gains.z
	scene.place(1600.0)
	step(scene, 120)
	check(not scene.precipitation.snow_batch.visible and scene.weather_audio.gains.z < outdoor_snow*0.1 and scene.sim.grip > 0.9, "tunnel roof blocks snow, keeps road sheltered and muffles snow audio")
	scene.place(100.0)
	step(scene, 12)
	check(scene.precipitation.snow_batch.visible and scene.weather_audio.gains.z > outdoor_snow*0.1, "snow and ambience return outside the tunnel")
	var snow := stopping_distance(scene)
	print("M6 actual playable full-brake from 43.2 km/h dry/rain/snow (m): ", [dry, wet, snow])
	check(dry_grip > wet_grip and wet_grip > scene.sim.grip, "same route samples distinct dry/wet/snow grip")
	check(is_finite(dry) and is_finite(wet) and is_finite(snow) and dry > 1.0 and wet > dry*1.05 and snow > wet*1.05, "actual brake input increases stopping distance on wet and snowy pavement")
	scene.handle(KEY_C)
	scene.handle(KEY_R)
	step(scene, 6)
	check(scene.cockpit and scene.weather.preset == "Snow" and scene.weather.hour == 0.0 and scene.camera.current, "camera changes and recovery preserve frozen midnight snow")
	scenario(scene, 0)
	var dry_again := stopping_distance(scene)
	check(is_finite(dry_again) and absf(dry_again-dry) < 0.1, "dry braking repeats after clearing the snow")
	scenario(scene, 0, 0, 1)
	var t: float = scene.weather.hour
	step(scene, 120)
	check(scene.weather.hour > t and scene.weather.hour < t + 0.1, "driving advances Dawn at the chosen rate")
	scene.handle(KEY_ESCAPE)
	t = scene.weather.hour
	step(scene, 120)
	check(scene.weather.hour == t and scene.weather_audio.gains == Vector3.ZERO and not scene.precipitation.rain_batch.visible and not scene.precipitation.snow_batch.visible, "pause freezes time and silences weather")
	menu.launch.pressed.emit()
	step(scene, 1)
	check(scene.weather.hour > t and scene.weather.hour < t+0.01, "Resume continues the clock without a jump")
	scenario(scene, 6)
	check(hud_shows(scene,"Cloudy"), "Cloudy available as a dry, overcast choice")
	scenario(scene, 5)
	check(scene.weather.preset == "Auto", "Auto selectable through the actual menu")
	scene.handle(KEY_ESCAPE)
	# Give the audio mixer wall-clock time to release stopped WAV playbacks;
	# fixed-step headless tests otherwise outrun even the dummy audio driver.
	await create_timer(0.25, true, false, true).timeout
	scene.free()
	await create_timer(0.25, true, false, true).timeout
	print("M6 scene: ", checks-failures, "/", checks, " checks")
	print("GHATLINE_M6_SCENE_PASS" if failures == 0 else "GHATLINE_M6_SCENE_FAILED")
	quit(0 if failures == 0 else 1)
