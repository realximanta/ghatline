extends SceneTree

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("Android M1: " + label)

func _press(index: int, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = true
	event.position = at
	root.push_input(event, true)

func _release(index: int, at: Vector2, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = false
	event.canceled = canceled
	event.position = at
	root.push_input(event, true)

func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	root.push_input(event, true)

func _tap(index: int, at: Vector2) -> void:
	_press(index, at)
	_release(index, at)
	await process_frame

func _run() -> void:
	Input.use_accumulated_input = false
	root.size = Vector2i(854, 480)
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	var touch: Control = road.android_touch
	if touch == null:
		push_error("Missing Android input overlay; specify -- --android-m1.")
		quit(1)
		return
	_expect(not road.driving and not road.menu.visible, "mobile start visible without desktop menu")
	_expect(road.selected_vehicle == "kaveri" and road.traffic.density == 0, "Kaveri profile with traffic off")
	await _tap(0, touch.layout().launch.get_center())
	_expect(road.driving and not road.hud.visible, "touch starts driving without desktop HUD")
	if not road.driving:
		quit(1)
		return
	var origin: Vector3 = road.sim.position
	var controls: Dictionary = touch.layout()
	var wheel: Vector2 = controls.wheel.get_center()
	var gas: Vector2 = controls.gas.get_center()
	var brake: Vector2 = controls.brake.get_center()
	_press(0, wheel)
	_press(1, gas)
	_drag(0, wheel - Vector2(34, 0))
	_expect(touch.sample(0.15).z > 0.25 and touch.sample(0.01).x == 1.0, "wheel and accelerator multitouch; left-positive steering")
	_drag(0, wheel + Vector2(40, 0))
	_expect(touch.sample(0.3).z < -0.3, "wheel steers right")
	_release(0, wheel, true)
	_expect(absf(touch.sample(0.25).z) < 0.01 and touch.sample(0.01).x == 1.0, "cancel recentres wheel without releasing gas")
	for i in 240:
		await physics_frame
	_expect(road.sim.running and road.sim.position.distance_to(origin) > 6.0 and absf(road.sim.speed) > 2.0, "actual sim starts ignition and travels down the route")
	_press(2, brake)
	var pedals: Vector3 = touch.sample(0.01)
	_expect(pedals.x == 0.0 and pedals.y == 1.0, "brake overrides simultaneous accelerator")
	var speed: float = absf(road.sim.speed)
	for i in 45:
		await physics_frame
	_expect(absf(road.sim.speed) < speed, "held brake slows the actual car")
	await _tap(3, controls.pause.get_center())
	_expect(not road.driving and touch.sample(0.01) == Vector3.ZERO, "pause clears held fingers")
	await _tap(4, touch.layout().mode.get_center())
	await _tap(5, touch.layout().sensitivity.get_center())
	_expect(touch.steering_mode == 1 and touch.sensitivity == 2, "switch steering mode and sensitivity")
	var cfg := ConfigFile.new()
	_expect(cfg.load("user://android-touch.cfg") == OK and cfg.get_value("drive", "steering_mode") == 1 and cfg.get_value("drive", "sensitivity") == 2, "steering options persisted on disk")
	await _tap(6, touch.layout().launch.get_center())
	controls = touch.layout()
	var left: Vector2 = controls.left.get_center()
	var right: Vector2 = controls.right.get_center()
	_press(7, left)
	_expect(touch.sample(0.25).z > 0.9, "left button at high sensitivity")
	_press(8, right)
	_expect(absf(touch.sample(0.25).z) < 0.01, "opposed steering buttons cancel")
	_release(7, left)
	_expect(touch.sample(0.25).z < -0.9, "right button after left release")
	_press(9, gas)
	touch.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_expect(not road.driving and touch.sample(0.01) == Vector3.ZERO, "app backgrounding pauses and clears steering and pedals")
	if failures.is_empty():
		print("GHATLINE_ANDROID_M1_OK ", checks)
	quit(0 if failures.is_empty() else 1)
