extends SceneTree

const M4Sky = preload("res://android_m4_atmosphere.gd")
const Weather = preload("res://weather.gd")
const WeatherSky = preload("res://weather_sky.gd")
var assertions := 0
var faults := 0

func check(passed: bool, what: String) -> void:
	assertions += 1
	if not passed:
		faults += 1
		printerr("Failed sky assertion: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var env := Environment.new()
	var authored_sky := Sky.new()
	env.sky = authored_sky
	env.sky.sky_material = ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	var anchor := Node3D.new()
	var art := M4Sky.new()
	root.add_child(anchor)
	anchor.add_child(sun)
	var mood := WeatherSky.new()
	mood.bind(env,sun)
	var sim := Weather.new()
	sim.set_preset("Clear",true)
	sim.set_hour(15.0)
	mood.apply(sim.snapshot())
	root.add_child(art)
	art.bind(env,anchor)
	art.apply_weather(sim.snapshot(),sun)
	check(env.sky==authored_sky and env.sky.sky_material==art.plate_mat,"original environment sky owns new sky material")
	check(env.sky.radiance_size==Sky.RADIANCE_SIZE_32,"bounded radiance")
	check(art.PLATE.get_width()==1024 and art.PLATE.get_height()==512,"photograph imported, not a missing/dummy asset")
	check(art.plate_mat.get_shader_parameter("plate")==art.PLATE,"real plate bound")
	check(art.bands.size()==2 and art.get_child_count()==2,"no new rendering nodes")
	check(art.bands[0].mesh.get_faces().size()==M4Sky.SIDES*18,"bounded ridge triangles")
	var colours := art.bands[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray
	var lo := 1.0
	var hi := 0.0
	for c in colours:
		lo=minf(lo,c.get_luminance())
		hi=maxf(hi,c.get_luminance())
	check(hi-lo>0.2,"illuminated crest separation")
	check(float(art.plate_mat.get_shader_parameter("light_level"))>0.95 and env.fog_sky_affect<0.05 and env.fog_density<0.0016 and sun.light_energy>0.6,"clear day shows the sky and controlled sun")
	var counter := art.applied
	art.apply_weather(sim.snapshot(),sun)
	check(art.applied==counter,"static conditions do not refresh cube")
	sim.set_preset("Heavy Rain", true)
	sim.set_hour(1.0)
	mood.apply(sim.snapshot())
	art.apply_weather(sim.snapshot(),sun)
	check(float(art.plate_mat.get_shader_parameter("light_level"))<0.1 and sun.light_energy==0.0,"night has no sunlight")
	check(float(art.plate_mat.get_shader_parameter("storm_level"))>0.69,"overcast")
	check(art.bands[0].material_override.albedo_color.get_luminance()<0.25,"night terrain not glowing")
	art.set_tier(0)
	check(env.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED and not art.bands[1].visible,"Eco")
	art.set_tier(2)
	check(env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY and art.bands[1].visible,"Detail")
	anchor.free()
	art.free()
	print("GHATLINE_ANDROID_M4_SKY ", assertions, " checks; ", faults, " failures")
	quit(1 if faults else 0)
