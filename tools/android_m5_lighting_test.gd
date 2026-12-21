extends SceneTree
## Tests real scene wiring and transitions. No synthetic screenshot/FPS assertions.
var checks := 0
var failures := 0

func test(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("M5 lighting: ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene: Node = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	var sun: DirectionalLight3D = scene.android_sun
	var env: Environment = scene.android_atmosphere.environment
	for region in ["val_sera", "lago_bruma", "col_vetro"]:
		test(scene.select_region(region), region + " select")
		scene.apply_android_graphics(1)
		scene.weather.set_preset("Clear", true)
		scene.weather.set_hour(15.0)
		scene._refresh_climate()
		var clear_fog := env.fog_density
		var clear_sun := sun.light_energy
		var clear_fill := env.ambient_light_energy
		var clear_opacity := sun.shadow_opacity
		test(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and clear_fill >= 0.46 and clear_fill < 0.64, "day fill without an extra light")
		test(sun.shadow_enabled and clear_opacity >= 0.65 and clear_opacity < 0.92, "bounded real cast shadow")
		test(clear_sun > clear_fill and clear_fog < 0.0016, "clear directional separation")
		test(env.fog_light_color.b > env.fog_light_color.r and env.fog_sky_affect < 0.05, "clear horizon, photographic sky")
		var updates: int = scene.android_atmosphere.applied
		for i in 4: scene._refresh_climate()
		test(scene.android_atmosphere.applied == updates, "no repeated sky refresh")
		scene.weather.set_hour(17.5)
		scene._refresh_climate()
		test(sun.light_energy > 0.0 and sun.light_energy < clear_sun, "sunset direction dims")
		test(sun.light_color.r > sun.light_color.b and env.ambient_light_color.b >= env.ambient_light_color.r, "warm sunset vs cool fill")
		scene.weather.set_preset("Heavy Rain", true)
		scene.weather.set_hour(15.0)
		scene._refresh_climate()
		test(sun.light_energy < clear_sun and sun.shadow_opacity < clear_opacity and sun.shadow_enabled, "overcast shadows without disabling them")
		test(env.ambient_light_energy > clear_fill and env.fog_density > clear_fog, "daytime rain fills from sky, denser distance veil")
		scene.weather.set_hour(1.0)
		scene._refresh_climate()
		test(sun.light_energy == 0 and env.ambient_light_energy < 0.22, "not daylight at night")
	scene.apply_android_graphics(0)
	test(not sun.shadow_enabled and env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED, "eco opts out")
	scene.apply_android_graphics(2)
	test(sun.shadow_enabled and env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY, "detail uses existing sky and shadows")
	test(scene.android_atmosphere.get_child_count() == 2 and env.sky.radiance_size == Sky.RADIANCE_SIZE_32, "bounded scene and sky budget")
	scene.free()
	await process_frame
	print("GHATLINE_ANDROID_M5_LIGHTING ", checks, " checks; ", failures, " failures")
	quit(1 if failures else 0)
