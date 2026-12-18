extends SceneTree

const SkyPresenter = preload("res://weather_sky.gd")
var failures := 0

func check(result: bool, title: String) -> void:
	if not result:
		failures += 1
		push_error(title)

func _initialize() -> void:
	var env := Environment.new()
	env.sky = Sky.new()
	var gradient := ProceduralSkyMaterial.new()
	env.sky.sky_material = gradient
	var sun := DirectionalLight3D.new()
	var presenter := SkyPresenter.new()
	presenter.bind(env, sun)
	var noon := {"hour":12.0,"daylight":1.0,"visibility_m":420.0}
	presenter.apply(noon)
	var noon_color := gradient.sky_top_color
	var noon_energy := sun.light_energy
	var clear_density := env.fog_density
	check(noon_energy > 1.0,"Direct sun must illuminate the road at clear noon")
	check(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,"Explicit ambient fill")
	presenter.apply(noon)
	check(presenter.updates == 1,"Identical state must not invalidate the sky")
	presenter.apply({"hour":0.0,"daylight":0.0,"visibility_m":143.0})
	check(sun.light_energy < 0.01,"No daylight at midnight")
	check(gradient.sky_top_color.get_luminance() < noon_color.get_luminance(),"Night darkens sky")
	check(env.ambient_light_energy >= 0.2,"Moonlit road remains legible")
	var night_color := gradient.sky_horizon_color
	presenter.apply({"hour":6.0,"daylight":0.5,"visibility_m":220.0})
	check(gradient.sky_horizon_color.r > gradient.sky_horizon_color.b,"Dawn has warm horizon")
	check(night_color != gradient.sky_horizon_color,"Night and dawn are visibly distinct")
	presenter.apply({"hour":12.0,"daylight":1.0,"visibility_m":47.0,"fog":1.0})
	check(env.fog_enabled and env.fog_density > clear_density*5.0,"Fog shortens sight distance")
	check(sun.light_energy < noon_energy and env.fog_light_color == gradient.sky_horizon_color,"Fog softens sunlight and blends horizon")
	presenter.apply({"hour":12.0,"daylight":1.0,"visibility_m":420.0,"cloud":1.0})
	check(sun.light_energy < noon_energy/2.0,"Cloud cover dims the sun before precipitation")
	var fog_ground := gradient.ground_bottom_color
	presenter.apply({"hour":12.0,"daylight":1.0,"visibility_m":80.0,"snow":1.0})
	check(gradient.ground_bottom_color.get_luminance() > fog_ground.get_luminance(),"Snow lightens lower sky")
	check(gradient == env.sky.sky_material and not sun.shadow_enabled and not env.volumetric_fog_enabled,"Reuse existing low-cost rendering path")
	sun.free()
	print("M6 weather sky: ", failures, " failures")
	quit(1 if failures else 0)

