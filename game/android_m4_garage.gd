extends RefCounted
## Thin mobile presenter: the real garage, economy and routes stay in the simulation.
## Merely opening the sheet or previewing a locked car must not spend credits.
const Fleet = preload("res://m9_vehicles.gd")
const Regions = preload("res://m11_regions.gd")
const Alps = preload("res://alps.gd")

static func available(road: Node) -> bool:
	return is_instance_valid(road) and road.has_method("android_m4_enabled") and road.android_m4_enabled()

static func _blocked(road: Node) -> String:
	if not available(road): return "This garage is available in Android M4."
	if road.driving: return "Pause after parking before changing your setup."
	if road.walker.on_foot: return "Return to the driver's seat first."
	if road.passengers.seated_count() > 0: return "Drop off your passenger first."
	if road.sim.running or road.kit.crank > 0.0: return "Switch off the engine first."
	if absf(road.sim.speed) > 0.15 or absf(road.sim.lateral) > 0.15 or absf(road.sim.yaw_rate) > 0.10:
		return "Park and let the car come to a complete stop."
	if road.ford.flooded or road.ford.water_depth > 0.02: return "Recover the car on dry ground first."
	return ""

static func _career_selected(road: Node) -> bool:
	return road.menu.mode_select.selected == road.GAME_MODES.find("career")

static func snapshot(road: Node) -> Dictionary:
	if not available(road): return {}
	var items: Array[Dictionary] = []
	for id: String in Fleet.IDS:
		var p := Fleet.profile(id)
		items.append({"id":id, "name":p.display_name,"category":p.category,"drivetrain":p.drive,
			"owned":bool(road.career.owned.has(id)), "price":int(road.career.price(id))})
	var region := String(Alps.region_id)
	var pending := String(road.pending_purchase)
	return {"vehicle_id":String(road.selected_vehicle),"vehicle_name":String(road.vehicle_profile.display_name),
		"region_id":region,"region_name":Alps.region_title(), "vehicle_ids":Fleet.IDS.duplicate(),
		"region_ids":Regions.IDS.duplicate(),"region_names":Regions.TITLES.duplicate(),"vehicles":items,
		"credits":float(road.career.credits()),"purchase_id":pending, "purchase_price":int(road.career.price(pending)),
		"notice":_blocked(road)}

static func choose_vehicle(road: Node, id: String) -> String:
	var blocked := _blocked(road)
	if not blocked.is_empty(): return blocked
	if not Fleet.IDS.has(id): return "Unknown vehicle."
	if (_career_selected(road) or road.mode_id == "career") and not road.career.owned.has(id):
		# A selection in a pending Career menu is a preview, not an authorization
		# to buy the free-roam car. Only an active career can spend its credits.
		if road.mode_id != "career" or not road.career.active or not _career_selected(road):
			return "Start Career, then pause to buy this car."
		road._choose_owned_vehicle(id)
		return "%s costs %d cr • %.0f cr available" % [Fleet.profile(id).display_name, road.career.price(id),road.career.credits()]
	if not road.select_vehicle(id): return "Could not select this vehicle."
	road.pending_purchase = ""
	road.menu.buy_vehicle.hide()
	return "Selected %s" % Fleet.profile(id).display_name

static func buy_vehicle(road: Node, id: String) -> String:
	var blocked := _blocked(road)
	if not blocked.is_empty(): return blocked
	if not Fleet.IDS.has(id): return "Unknown vehicle."
	if road.mode_id != "career" or not road.career.active or not _career_selected(road): return "Start Career to buy a car."
	if road.career.owned.has(id): return "Already owned."
	if id != road.pending_purchase: return "Select this car first to confirm its price."
	road._buy_pending_vehicle()
	if not road.career.owned.has(id):
		return "Need %d cr for %s; balance %.0f cr." % [road.career.price(id),Fleet.profile(id).display_name,road.career.credits()]
	return "%s purchased • %.0f cr left" % [Fleet.profile(id).display_name,road.career.credits()]

static func choose_region(road: Node, id: String) -> String:
	var blocked := _blocked(road)
	if not blocked.is_empty(): return blocked
	if not Regions.IDS.has(id): return "Unknown region."
	if id != "val_sera" and (road.mode_id != "free_roam" or road.menu.mode_select.selected != road.GAME_MODES.find("free_roam")):
		return "Use Free Roam for the other regions; courses are in Val Sera."
	if not road.select_region(id): return "Could not travel to this region."
	return "Region: %s" % Alps.region_title()
