extends RefCounted
## Mobile menu commands operate on the Windows road's real weather, traffic and
## enforcement systems. Persist preferences separately from active Career rules.
const CONFIG := "user://android-m4-world.cfg"
const META := &"android_m4_world_preferences"
const HOURS := [6.0,12.0,16.5,18.0,0.0]
const DENSITY := ["Off","Light","Normal","Busy"]
const DAY_LABELS := ["24 min","12 min","48 min","Frozen"]
const DEFAULTS := {"weather":0,"time":2,"day":3,"particles":0,"traffic":1,"fines":1}
const COUNTS := {"weather":7,"time":5,"day":4,"particles":2,"traffic":4,"fines":2}

static func particle_budget(quality: int) -> float:
	return [0.25,0.50,0.75][clampi(quality,0,2)]

static func _m4(road) -> bool:
	return is_instance_valid(road) and road.has_method("android_m4_enabled") and road.android_m4_enabled()

static func _prefs(road) -> Dictionary:
	if road.has_meta(META):
		return road.get_meta(META)
	var settings := ConfigFile.new()
	var values := DEFAULTS.duplicate()
	if settings.load(CONFIG) == OK:
		for id: String in DEFAULTS:
			var v: Variant = settings.get_value("world",id,DEFAULTS[id])
			if v is int and v >= 0 and v < int(COUNTS[id]):
				values[id] = v
	road.set_meta(META,values)
	return values

static func _restricted(road) -> bool:
	return road.mode_id in ["career","driving_school"] or road.menu.mode_select.selected in [3,4]

static func _apply(road, id: String, n: int) -> void:
	var menu = road.menu
	match id:
		"weather":
			menu.weather_preset.select(n)
			road.weather.set_preset(menu.PRESETS[n],true)
			road._refresh_climate()
		"time":
			var hour: float = HOURS[n]
			var desktop_index: int = menu.START_HOURS.find(hour)
			if desktop_index >= 0: menu.time_of_day.select(desktop_index)
			road.weather.set_hour(hour)
			road._refresh_climate()
		"day":
			menu.day_length.select(n)
			road.weather.set_day_length(menu.DAY_SECONDS[n])
		"particles":
			menu.weather_effects.set_pressed_no_signal(n != 0)
			road.precipitation.set_enabled(n != 0)
		"traffic":
			road._val_traffic = n
			if not road._is_expansion():
				road.set_traffic_density(n)
		"fines":
			road._free_fines = n != 0
			road.enforcement.enabled = n != 0 or road.mode_id in ["career","driving_school"]
			menu.enforcement_switch.set_pressed_no_signal(road.enforcement.enabled)
			road.merge_watch.reset()
			road._refresh_road_hud()

static func restore(road) -> void:
	if not _m4(road):
		return
	var prefs := _prefs(road)
	for id: String in DEFAULTS:
		_apply(road,id,prefs[id])
	road.precipitation.budget = particle_budget(road.android_quality)

static func snapshot(road) -> Dictionary:
	if not _m4(road):
		return {}
	var mins := posmod(roundi(road.weather.hour * 60.0),1440)
	var day_index := maxi(0,road.menu.DAY_SECONDS.find(road.weather.day_length_s))
	var region_free: bool = road._is_expansion()
	return {"weather":str(road.weather.preset), "time":"%02d:%02d" % [floori(mins/60.0),posmod(mins,60)],
		"day":DAY_LABELS[day_index], "particles":"On" if road.precipitation.enabled else "Off",
		"traffic":"Val Sera only" if region_free else DENSITY[clampi(road.traffic.density,0,3)],
		"fines":"Val Sera only" if region_free else ("Required" if road.mode_id in ["career","driving_school"] else ("On" if road.enforcement.enabled else "Off"))}

static func cycle(road, id: String, direction := 1) -> String:
	if not _m4(road) or not COUNTS.has(id):
		return "World option unavailable."
	if road.driving:
		return "Pause driving before changing world options."
	if direction == 0:
		return str(snapshot(road)[id])
	if id in ["fines","traffic"]:
		if road._is_expansion():
			return "Traffic and fines are available in Val Sera."
		if _restricted(road):
			return "Road rules are locked for Career and Driving School."
	var prefs := _prefs(road)
	var next := posmod(int(prefs[id])+signi(direction),int(COUNTS[id]))
	prefs[id] = next
	_apply(road,id,next)
	var config := ConfigFile.new()
	for key: String in DEFAULTS:
		config.set_value("world",key,prefs[key])
	if config.save(CONFIG) != OK:
		return "Applied for this drive; could not save the preference."
	return "%s: %s" % [id.capitalize(), snapshot(road)[id]]
