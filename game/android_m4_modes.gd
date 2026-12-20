extends RefCounted
## Touch facade over the actual mode menu. Never writes to physics, money,
## objectives, saves, or mode_id. A choice only previews until launch().
const ObjectiveTypes := preload("res://m10_objectives.gd")
var road: Node
var last_error := ""
var started_once := false

func _init(scene: Node) -> void:
	road = scene
	started_once = road.driving or road.ticks > 0

func _deny(reason: String) -> bool:
	last_error = reason
	return false

func select_mode(index: int) -> bool:
	if road.driving:
		return _deny("Pause before choosing a mode.")
	var menu: OptionButton = road.menu.mode_select
	if index < 0 or index >= menu.item_count:
		return _deny("Unknown driving mode.")
	if index != menu.selected:
		menu.select(index)
		menu.item_selected.emit(index)
	last_error = ""
	return true

func cycle_mode(direction: int = 1) -> bool:
	var menu: OptionButton = road.menu.mode_select
	return select_mode(posmod(menu.selected + signi(direction), menu.item_count))

func select_trip(index: int) -> bool:
	if road.driving or road.GAME_MODES[road.menu.mode_select.selected] != "road_trip":
		return _deny("Pause and choose Road Trip to change the itinerary.")
	var menu: OptionButton = road.menu.trip_select
	if index < 0 or index >= menu.item_count:
		return _deny("Unknown road trip.")
	if index != menu.selected:
		menu.select(index)
		menu.item_selected.emit(index)
	last_error = ""
	return true

func cycle_trip(direction: int = 1) -> bool:
	var menu: OptionButton = road.menu.trip_select
	return select_trip(posmod(menu.selected + signi(direction), menu.item_count))

func launch() -> bool:
	if road.driving:
		return _deny("Already driving.")
	if road.rig_setup.visible:
		return _deny("Close driver setup before starting.")
	# Pass.start owns the park/engine/passenger/ford conditions. Do not
	# flatten them into a mobile-only switch or fire ignition after rejection.
	road.start()
	if not road.driving:
		var why := String(road.menu.mode_hint.text).strip_edges()
		return _deny(why if not why.is_empty() else "Park safely before switching modes.")
	last_error = ""
	started_once = true
	return true

func resume() -> bool:
	if road.driving:
		return _deny("Already driving.")
	if not select_mode(road.GAME_MODES.find(road.mode_id)):
		return false
	if road.mode_id == "road_trip" and not select_trip(road.trip_choice):
		return false
	return launch()

func status() -> Dictionary:
	var index: int = road.menu.mode_select.selected
	var trip_index: int = road.menu.trip_select.selected
	var selected: String = road.GAME_MODES[index]
	var label: String = road.menu.mode_select.get_item_text(index)
	var matches: bool = selected == road.mode_id and (selected != "road_trip" or trip_index == road.trip_choice)
	var summary := "Free Roam · %s" % road.Alps.region_title()
	match road.mode_id:
		"road_trip", "off_road":
			summary = road.objectives.summary()
			if not road.trip_store.warning.is_empty():
				summary += " · " + road.trip_store.warning
		"career": summary = road.career.summary()
		"driving_school": summary = String(road.school.hud_text()).replace("Press R", "Tap Reset")
	var hint: String = {
		"free_roam": "Choose a car and explore the Alpine passes.",
		"road_trip": "Visit the stops in order. Checkpoints save offline.",
		"off_road": "Follow the gravel route and cross the ford without flooding.",
		"career": "Deliver parcels and passengers; budget for fuel, repairs and fines.",
		"driving_school": "Practise a controlled start, braking, turning and stopping.",
	}.get(selected, "")
	if selected != "free_roam" and road._is_expansion():
		hint += " This mode starts in Val Sera."
	return {"mode": selected, "trip": trip_index, "active_mode": String(road.mode_id),
		"active_trip": int(road.trip_choice), "label": label,
		"itinerary": String(ObjectiveTypes.TRIP_NAMES[trip_index]), "summary": summary,
		"hint": hint, "error": last_error,
		"action": "Resume drive" if matches and started_once else "Start " + label}
