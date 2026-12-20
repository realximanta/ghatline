extends RefCounted
## Extra mobile controls, backed by the Windows vehicle systems. No global
## virtual keyboard events: only the Stage-4 touch overlay may route input.
## Coordinates are in the overlay's 360-high logical coordinate space.
const TITLES := ["Cabin", "Drivetrain", "Roadside"]
const PAGES := [
	["left_signal", "hazard", "right_signal", "wiper", "window", "door", "horn", "seat_down", "seat_up"],
	["clutch_mode", "gear_reverse", "gear_neutral", "clutch", "hand", "traction", "gear_down", "gear_up", "four_wheel"],
	["hand", "exit_car", "fuel", "service", "gps_prev", "gps_next", "gps", "mirrors", "lamp_mode"],
]
const KEYS := {
	"left_signal": KEY_Z, "right_signal": KEY_X, "hazard": KEY_V, "wiper": KEY_J,
	"window": KEY_U, "door": KEY_O, "seat_down": KEY_PAGEDOWN, "seat_up": KEY_PAGEUP,
	"clutch_mode": KEY_M, "gear_reverse": KEY_B, "gear_neutral": KEY_0, "traction": KEY_T,
	"gear_down": KEY_Q, "gear_up": KEY_E, "four_wheel": KEY_7,
	"exit_car": KEY_P, "gps_prev": KEY_BRACKETLEFT, "gps_next": KEY_BRACKETRIGHT,
	"gps": KEY_N, "mirrors": KEY_F4, "lamp_mode": KEY_L,
}
const LABELS := {
	"left_signal": "Left signal", "right_signal": "Right signal", "hazard": "Hazards",
	"window": "Window", "door": "Door", "seat_down": "Seat down", "seat_up": "Seat up",
	"horn": "Hold horn", "hand": "Hold handbrake", "clutch": "Hold clutch",
	"gear_reverse": "Reverse", "gear_neutral": "Neutral", "gear_up": "Gear +", "gear_down": "Gear −",
	"exit_car": "Exit car", "fuel": "Hold fuel", "service": "Hold service",
	"gps_prev": "Previous target", "gps_next": "Next target", "gps": "GPS view",
}
var page := 0

func layout(w: float, h: float) -> Dictionary:
	var regions := {}
	var content := minf(w - 28.0, 532.0)
	var gap := 6.0
	var col := (content - 2.0 * gap) / 3.0
	var row := minf(51.0, (h - 120.0) / 4.0)
	var x := (w - content) * 0.5
	var y := 57.0
	for n in PAGES[page].size():
		regions[PAGES[page][n]] = Rect2(x + float(n % 3) * (col + gap), y + float(n / 3) * (row + gap), col, row)
	var nav_y := y + 3.0 * (row + gap) + 8.0
	regions["more_prev"] = Rect2(x, nav_y, col, 42.0)
	regions["more_next"] = Rect2(x + 2.0 * (col + gap), nav_y, col, 42.0)
	return regions

func release(c: Control, action: String) -> void:
	if not is_instance_valid(c) or not c.road.driving or c.road.walker.on_foot:
		return
	if action == "more_next" or action == "more_prev":
		page = posmod(page + (1 if action == "more_next" else -1), PAGES.size())
		return
	if action in PAGES[page] and KEYS.has(action):
		c.road.handle(int(KEYS[action])) # Reuses stationary, safe-exit and drivetrain interlocks.
	# Holds are sampled in physics, never latched/toggled here.

func _description(c: Control, action: String) -> String:
	var road = c.road
	match action:
		"wiper": return ["Wipers: off","Wipers: low","Wipers: high"][clampi(road.kit.wiper,0,2)]
		"clutch_mode": return "Clutch: auto" if road.sim.assist else "Clutch: manual"
		"traction": return "Loose grip: on" if road.ford.traction_assist else "Loose grip: off"
		"four_wheel": return "Drive: 4H" if road.sim.four_wheel else ("Drive: 2H" if road.vehicle_profile.drive == "2H/4H" else "4H: SUV only")
		"mirrors": return ["Mirrors: off","Mirrors: low","Mirrors: high"][clampi(road.kit.quality,0,2)]
		"lamp_mode": return ["Lamps: off","Lamps: dipped","Lamps: high"][clampi(road.kit.lights,0,2)]
		"more_prev": return "‹  Previous"
		"more_next": return "Next  ›"
	return LABELS.get(action, action)

func _lit(c: Control, action: String) -> bool:
	if c._held(action):
		return true
	var kit = c.road.kit
	match action:
		"left_signal": return kit.signal_dir == -1
		"right_signal": return kit.signal_dir == 1
		"hazard": return kit.signal_dir == 2
		"window": return kit.glass_down
		"door": return kit.door_open
		"wiper": return kit.wiper > 0
		"four_wheel": return c.road.sim.four_wheel
		"clutch_mode": return not c.road.sim.assist
	return false

func paint(c: Control, regions: Dictionary) -> void:
	for action in PAGES[page] + ["more_prev", "more_next"]:
		if regions.has(action):
			var rect: Rect2 = regions[action]
			c._button(rect, _description(c, action), _lit(c, action))
	if regions.has("more_prev") and regions.has("more_next"):
		var middle: Vector2 = (regions.more_prev.get_center() + regions.more_next.get_center()) * 0.5
		c._caption(middle, "%s   %d/3" % [TITLES[page],page + 1], 13, Color("e3efd9"))
		var hint: String = ["Tap switches. Press and hold the horn.", "For manual shifts, hold the clutch and select a gear.", "Stop, hold handbrake and tap Exit car. Fuel and service at the station."][page]
		c._caption(middle + Vector2(0, 46), hint, 11, Color("c4d2ca"))
