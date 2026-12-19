extends SceneTree
## The presenter may colour the atmosphere, never change game visibility/surface
## physics or require a second light, reflection refresh, or a volumetric pass.
const A = preload("res://alps.gd")
const Model = preload("res://weather.gd")
const Presenter = preload("res://weather_sky.gd")
var errors := 0
var n := 0

func check(ok:bool,label:String)->void:
	n+=1
	if not ok:
		errors+=1
		push_error(label)

func _initialize()->void:
	var model := Model.new()
	var presenter := Presenter.new()
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky
	presenter.bind(env,sun)
	var distance_by_preset := {}
	var tops := []
	var max_rain_luma := 0.0
	for id in ["val_sera","lago_bruma","col_vetro"]:
		A.set_region(id)
		model.set_hour(14.0)
		model.set_preset("Clear",true)
		presenter.apply(model.snapshot())
		tops.append(sky.sky_top_color)
		var noon_top := sky.sky_top_color
		var noon_horizon := sky.sky_horizon_color
		var noon_sun := sun.light_energy
		for preset in ["Clear","Rain","Fog","Snow","Heavy Rain"]:
			model.set_preset(preset,true)
			var state := model.snapshot()
			var copy := state.duplicate(true)
			presenter.apply(state)
			check(state==copy and state==model.snapshot(),"Presenter mutated simulation: "+preset)
			var density := env.fog_density
			check(absf(density-clampf(1.05/model.visibility_m,0.0007,0.033))<0.000001,"Wrong density at "+preset)
			if distance_by_preset.has(preset):
				check(is_equal_approx(distance_by_preset[preset],density),"Palette altered optical range in "+id)
			else:
				distance_by_preset[preset]=density
			var updates := presenter.updates
			presenter.apply(state)
			check(updates==presenter.updates,"Duplicate palette write")
			check(sky.sky_horizon_color==env.fog_light_color and sky.sky_horizon_color==sky.ground_horizon_color,"Visible horizon seam")
			if preset=="Rain":
				check(sun.light_energy<noon_sun and sky.sky_top_color!=noon_top,"Rain needs distinct cover, not just darker road")
				max_rain_luma=sky.sky_top_color.get_luminance()
			if preset=="Snow":
				check(sky.sky_top_color.get_luminance()>max_rain_luma,"Snow and rain must not share the same ceiling")
		model.set_hour(17.65)
		model.set_preset("Clear",true)
		presenter.apply(model.snapshot())
		check(sky.sky_horizon_color.r>sky.sky_horizon_color.b and sky.sky_horizon_color.r-sky.sky_horizon_color.b>noon_horizon.r-noon_horizon.b+0.12,"Low sun should warm the horizon")
		model.set_hour(0)
		presenter.apply(model.snapshot())
		check(sun.light_energy==0.0 and env.ambient_light_energy>=0.20,"Night must remain legible without sunlight")
	check(tops[0]!=tops[1] and tops[1]!=tops[2] and tops[0]!=tops[2],"All three skies should have a distinct fair-weather cue")
	model.set_hour(14.0)
	presenter.apply(model.snapshot())
	var previous := presenter.updates
	A.set_region("val_sera")
	presenter.apply(model.snapshot())
	check(presenter.updates==previous+1 and sky.sky_top_color==tops[0],"Invalidate sky at identical hour/weather across regions")
	check(not env.volumetric_fog_enabled and not sun.shadow_enabled and env.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED,"Renderer budget changed")
	sun.free()
	print("M11.1 atmospheric checks: ",n,", failures: ",errors)
	if errors==0: print("GHATLINE_M111_LIGHTING_PASS")
	quit(1 if errors else 0)
