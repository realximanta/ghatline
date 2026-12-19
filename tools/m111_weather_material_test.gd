extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var player = load("res://pass.tscn")
	if player == null:
		quit(1)
		return
	var scene = player.instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	var mat: ShaderMaterial = scene.terrain.ground_material
	if mat == null:
		push_error("Missing shared terrain material")
		quit(1)
		return
	for p in ["Clear","Rain","Snow"]:
		scene.weather.set_preset(p,true)
		scene._refresh_climate()
		if not (is_equal_approx(float(mat.get_shader_parameter("scenic_wetness")),scene.weather.wetness) and
				is_equal_approx(float(mat.get_shader_parameter("scenic_snow")),scene.weather.snow_cover) and
				is_equal_approx(float(mat.get_shader_parameter("scenic_wind")),scene.weather.wind)):
			push_error("Incorrect weather material parameters for "+p)
			scene.free()
			quit(1)
			return
	scene.free()
	print("GHATLINE_M111_WEATHER_MATERIAL_PASS")
	quit(0)
