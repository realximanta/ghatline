extends Control
## Android M1: a touch-only presentation/input layer; the existing car solver
## still receives ordinary throttle, brake and left-positive steering values.
const Tuning = preload("res://android_drive_tuning.gd")
const SETTINGS := "user://android-touch.cfg"
const SENSITIVITY := [0.70, 1.0, 1.40]
const TINT := Color("d4eea0")
const INK := Color("071917e6")
const TEXT := Color("fff5e4")
const SUB := Color("c0d4cd")

var road: Node3D
var steering_mode := 0
var sensitivity := 1
var quality := 1
var sound_level := 1.0
var gas_value := 0.0
var brake_value := 0.0
var legacy := OS.get_cmdline_user_args().has("--android-legacy-m1")
var fingers := {}
var wheel_origin := 0.0
var wheel_target := 0.0
var steering := 0.0
var settled := false
var panel_state := false
var m3_hud: RefCounted
var m4_actions: RefCounted
var m4_walk: RefCounted
var m4_menu: Control
var more_open := false
var foot_state := false
var _button_styles: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		steering_mode = clampi(int(cfg.get_value("drive", "steering_mode", 0)), 0, 1)
		sensitivity = clampi(int(cfg.get_value("drive", "sensitivity", 1)), 0, 2)
		quality = clampi(int(cfg.get_value("drive", "quality", 1)), 0, 2)
		sound_level = clampf(float(cfg.get_value("drive", "sound_level", 1.0)), 0.0, 1.0)
	panel_state = road.driving
	if not legacy and road.has_method("android_m3_enabled") and road.android_m3_enabled():
		m3_hud = preload("res://android_m3_hud.gd").new()
	if not legacy and road.has_method("android_m4_enabled") and road.android_m4_enabled():
		m4_actions = preload("res://android_m4_touch_actions.gd").new()
		m4_walk = preload("res://android_m4_touch_walk.gd").new()
		foot_state = bool(road.walker.on_foot)
		m4_menu = preload("res://android_m4_menu.gd").new()
		m4_menu.setup(road,self)
		add_child(m4_menu)
		var mirrors := preload("res://android_m4_mirrors.gd").new()
		mirrors.name = "M4CabinMirrors"
		add_child(mirrors)
		mirrors.setup(road,self)
	settled = true

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("drive", "steering_mode", steering_mode)
	cfg.set_value("drive", "sensitivity", sensitivity)
	cfg.set_value("drive", "quality", quality)
	cfg.set_value("drive", "sound_level", sound_level)
	cfg.save(SETTINGS)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		clear_inputs()
		if settled and road.driving:
			road.handle(KEY_ESCAPE)

func clear_inputs() -> void:
	fingers.clear()
	more_open = false
	if m4_walk != null:
		m4_walk.clear()
	wheel_origin = 0.0
	wheel_target = 0.0
	steering = 0.0
	gas_value = 0.0
	brake_value = 0.0

func _sync_context() -> void:
	var foot := bool(road.walker.on_foot) if m4_walk != null else false
	if road.driving != panel_state or foot != foot_state:
		clear_inputs()
		panel_state = road.driving
		foot_state = foot

func walk_movement() -> Vector2:
	return m4_walk.movement() if m4_walk != null and road.driving and foot_state else Vector2.ZERO

func walk_interacting() -> bool:
	return m4_walk != null and road.driving and foot_state and m4_walk.interacting()

func _process(_dt: float) -> void:
	_sync_context()
	queue_redraw()

func sample(dt: float) -> Vector3:
	var left := float(_held("left"))
	var right := float(_held("right"))
	var desired := wheel_target if steering_mode == 0 else left - right
	var brake := float(_held("brake"))
	if legacy:
		steering = move_toward(steering, clampf(desired * float(SENSITIVITY[sensitivity]), -1.0, 1.0), dt * 6.0)
		return Vector3(float(_held("gas")) if brake == 0.0 else 0.0, brake, steering)
	var target := Tuning.steering_target(desired, road.sim.speed, SENSITIVITY[sensitivity])
	steering = Tuning.ramp(steering, target, dt, 11.0 if absf(target) > 0.001 else 13.0, 4.6)
	gas_value = move_toward(gas_value, float(_held("gas")), dt * (3.5 if _held("gas") else 7.0))
	brake_value = move_toward(brake_value, brake, dt * (8.0 if brake > 0.0 else 10.0))
	if brake > 0.0:
		gas_value = 0.0
	return Vector3(gas_value, brake_value, steering)

func _held(action: String) -> bool:
	return fingers.values().has(action)

func ui_scale() -> float:
	return 1.0 if legacy else maxf(0.1, size.y / 360.0)

func event_point(point: Vector2) -> Vector2:
	return point / ui_scale()

func layout() -> Dictionary:
	var w := size.x / ui_scale()
	var h := size.y / ui_scale()
	if not road.driving:
		if m4_menu != null: return {}
		var x := (w - 306.0) * 0.5
		var y := (h - (246.0 if legacy else 303.0)) * 0.5
		return {
			"launch": Rect2(x + 16, y + 82, 274, 49),
			"mode": Rect2(x + 16, y + 141, 274, 42),
			"sensitivity": Rect2(x + 16, y + 192, 274, 42),
			"quality": Rect2(x + 16, y + 244, 132, 42),
			"sound": Rect2(x + 158, y + 244, 132, 42),
		}
	if m4_walk != null and bool(road.walker.on_foot):
		var walk_regions: Dictionary = {"pause": Rect2(w - 82, 15, 66, 42)}
		walk_regions.merge(m4_walk.layout(w,h))
		return walk_regions
	if m4_actions != null and more_open:
		var action_regions: Dictionary = {"m4_close": Rect2(w - 76, 8, 62, 38)}
		action_regions.merge(m4_actions.layout(w,h))
		return action_regions
	var regions := {
		"pause": Rect2(w - 82, 15, 66, 42),
		"camera": Rect2(w - 156, 15, 66, 42),
		"reset": Rect2(w - 230, 15, 66, 42),
		"ignition": Rect2(w - 104, h - 166, 84, 44),
		"upshift": Rect2(w - 194, h - 144, 35, 40),
		"downshift": Rect2(w - 154, h - 144, 35, 40),
		"gas": Rect2(w - 104, h - 107, 84, 87),
		"brake": Rect2(w - 194, h - 96, 75, 76),
	}
	if m3_hud != null:
		# Keep the lamp row clear of the cluster on narrow landscape viewports.
		regions["lights"] = Rect2(w - 304, 15, 66, 42) if w >= 506.0 else Rect2(w - 82, 62, 66, 42)
	if m4_actions != null:
		regions["m4_more"] = Rect2(w - (82 if w >= 506 else 155), 64, 66, 42)
		# Reachable alongside steering, gas, reverse and sequential shifts.
		var center := w * 0.5
		regions["hand"] = Rect2(center - 40, h - 53, 80, 44)
		if not road.sim.assist:
			regions["clutch"] = Rect2(center - 40, h - 102, 80, 44)
	if steering_mode == 0:
		regions["wheel"] = Rect2(22, h - 161, 138, 138)
	else:
		regions["left"] = Rect2(22, h - 100, 68, 75)
		regions["right"] = Rect2(101, h - 100, 68, 75)
	return regions

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if press_at(event.index, event_point(event.position)):
				get_viewport().set_input_as_handled()
		elif release_at(event.index, event_point(event.position), not event.canceled):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and drag_at(event.index, event_point(event.position)):
		get_viewport().set_input_as_handled()

func press_at(index: int, point: Vector2) -> bool:
	_sync_context()
	if fingers.has(index):
		return true
	var regions := layout()
	for id: String in regions:
		var rect: Rect2 = regions[id]
		if not rect.has_point(point):
			continue
		if id == "wheel":
			if _held("wheel"):
				return true
			wheel_origin = point.x
		fingers[index] = id
		if m4_walk != null and foot_state and id != "pause":
			m4_walk.press(self,id,index,point)
		return true
	return more_open

func drag_at(index: int, point: Vector2) -> bool:
	if not fingers.has(index):
		return false
	if m4_walk != null and foot_state and fingers[index] != "pause":
		m4_walk.drag(self,fingers[index],index,point)
	elif fingers[index] == "wheel":
		wheel_target = clampf((wheel_origin - point.x) / 59.0, -1.0, 1.0)
	elif more_open and fingers[index] in ["fuel", "service", "horn"]:
		var bounds: Rect2 = layout().get(fingers[index],Rect2())
		if not bounds.has_point(point):
			fingers[index] = "" # Sliding off ends the hold until a new press.
	return true

func release_at(index: int, point: Vector2, activate := true) -> bool:
	if not fingers.has(index):
		return false
	var action: String = fingers[index]
	fingers.erase(index)
	if action == "wheel":
		wheel_target = 0.0
		return true
	var regions := layout()
	var valid: bool = activate and regions.has(action) and regions[action].has_point(point)
	if m4_walk != null and foot_state and road.driving and action != "pause":
		m4_walk.release(self,action,index,point,valid)
		_sync_context()
		return true
	if not valid:
		return true
	if action in ["m4_more", "m4_close"]:
		clear_inputs()
		more_open = action == "m4_more"
		queue_redraw()
		return true
	if more_open and m4_actions != null:
		m4_actions.release(self,action)
		if action in ["more_prev","more_next"]:
			# No hidden hold may survive a page change.
			clear_inputs()
			more_open = true
		_sync_context()
		queue_redraw()
		return true
	match action:
		"launch":
			road.start()
			if road.driving and not road.sim.running and road.kit.crank <= 0.0 and (m4_actions == null or (road.ticks == 0 and not bool(road.walker.on_foot))):
				road.handle(KEY_I)
			clear_inputs()
		"pause":
			clear_inputs()
			road.handle(KEY_ESCAPE)
		"camera": road.handle(KEY_C)
		"reset": road.handle(KEY_R)
		"lights": road.handle(KEY_L)
		"ignition": road.handle(KEY_K if road.sim.running else KEY_I)
		"upshift": road.handle(KEY_E)
		"downshift": road.handle(KEY_Q)
		"mode":
			steering_mode = 1 - steering_mode
			clear_inputs()
			_save()
		"sensitivity":
			sensitivity = (sensitivity + 1) % SENSITIVITY.size()
			_save()
		"quality":
			if not legacy:
				quality = (quality + 1) % 3
				road.apply_android_graphics(quality)
				_save()
		"sound":
			if not legacy:
				sound_level = 0.55 if sound_level > 0.8 else (0.0 if sound_level > 0.0 else 1.0)
				_save()
	return true

func _caption(center: Vector2, caption: String, font_size: int, tint: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-width * 0.5, font_size * 0.34), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

func _button(rect: Rect2, caption: String, active: bool, primary := false) -> void:
	var lit := primary or active
	if not _button_styles.has(lit):
		var skin := StyleBoxFlat.new()
		skin.bg_color = TINT if lit else INK
		skin.border_color = TINT if lit else Color("99b9a3af")
		skin.set_border_width_all(1)
		skin.set_corner_radius_all(11)
		_button_styles[lit] = skin
	var box: StyleBoxFlat = _button_styles[lit]
	draw_style_box(box, rect)
	_caption(rect.get_center(), caption, 16, INK if primary or active else TEXT)

func _draw() -> void:
	if not settled:
		return
	var regions := layout()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ui_scale())
	if not road.driving:
		if m4_menu != null: return
		var center := size * (0.5 / ui_scale())
		if not legacy:
			center.y -= 28.5
		draw_rect(Rect2(center - Vector2(153, 123), Vector2(306, 246 if legacy else 303)), INK)
		_caption(center + Vector2(0, -95), "GHATLINE", 30, TEXT)
		_caption(center + Vector2(0, -63), "VAL SERA  /  KAVERI  /  ANDROID TEST", 12, TINT)
		_button(regions.launch, "Resume drive" if road.ticks > 0 else "Start drive", _held("launch"), true)
		_button(regions.mode, "Steering: " + ("Virtual wheel" if steering_mode == 0 else "Left / right buttons"), _held("mode"))
		_button(regions.sensitivity, "Sensitivity: " + ["Low", "Normal", "High"][sensitivity], _held("sensitivity"))
		if not legacy:
			_button(regions.quality, ["Eco", "Balanced", "Detail"][quality], _held("quality"))
			_button(regions.sound, "Sound: " + ("Full" if sound_level > 0.8 else ("Soft" if sound_level > 0.0 else "Off")), _held("sound"))
		return
	if m4_walk != null and bool(road.walker.on_foot):
		m4_walk.paint(self,regions)
		_button(regions.pause,"Pause",_held("pause"))
		return
	if m4_actions != null and more_open:
		draw_rect(Rect2(Vector2.ZERO,size / ui_scale()),Color("#0c1a22f5"))
		_caption(Vector2(102, 28),"DRIVING CONTROLS", 15, TINT)
		_button(regions.m4_close,"Close",_held("m4_close"))
		m4_actions.paint(self,regions)
		return
	if m3_hud != null:
		m3_hud.paint(self, regions)
		if m4_actions != null:
			_button(regions.m4_more,"More",_held("m4_more"))
			_button(regions.hand,"Park brake",_held("hand"))
			if regions.has("clutch"):
				_button(regions.clutch,"Clutch",_held("clutch"))
		return
	draw_rect(Rect2(15, 15, 174, 54), INK)
	var speed := roundi(absf(road.sim.speed) * 3.6)
	_caption(Vector2(102, 36), "%d km/h    G%d" % [speed, road.sim.gear], 21, TEXT)
	_caption(Vector2(102, 56), "VAL SERA  /  %s" % ("ENGINE ON" if road.sim.running else "ENGINE OFF"), 11, SUB)
	_button(regions.pause, "Pause", _held("pause"))
	_button(regions.camera, "View", _held("camera"))
	_button(regions.reset, "Reset", _held("reset"))
	_button(regions.ignition, "Ignition", _held("ignition"))
	_button(regions.upshift, "+", _held("upshift"))
	_button(regions.downshift, "−", _held("downshift"))
	_button(regions.gas, "Gas", _held("gas"))
	_button(regions.brake, "Brake", _held("brake"))
	if steering_mode == 0:
		var hub: Vector2 = regions.wheel.get_center()
		draw_circle(hub, 68, INK, true, -1.0, true)
		draw_arc(hub, 63, 0, TAU, 48, TINT if _held("wheel") else SUB, 5, true)
		for i in 3:
			var spoke := Vector2.from_angle(i * TAU / 3.0 - steering * 1.22)
			draw_line(hub + spoke * 13, hub + spoke * 60, SUB, 4, true)
		draw_circle(hub, 12, TINT, true, -1.0, true)
	else:
		_button(regions.left, "Left", _held("left"))
		_button(regions.right, "Right", _held("right"))
