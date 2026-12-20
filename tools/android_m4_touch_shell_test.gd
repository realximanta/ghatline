extends SceneTree
## Event-level mobile smoke: exercise the same screen input path as Android.
var road: Node
var touch: Control
var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func at(id: String) -> Vector2:
	return touch.layout()[id].get_center() * touch.ui_scale()

func finger(index: int, point: Vector2, down: bool, cancel := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = point
	e.pressed = down
	e.canceled = cancel
	root.push_input(e,true)

func tap(id: String, index := 1, cancelled := false) -> void:
	var point: Vector2 = touch.m4_menu.buttons.launch.get_global_rect().get_center() if id == "launch" and touch.m4_menu != null else at(id)
	finger(index,point,true)
	finger(index,point,false,cancelled)

func check_layout(label: String) -> void:
	var r: Dictionary = touch.layout()
	var keys := r.keys()
	var size_box := Rect2(Vector2.ZERO, touch.size / touch.ui_scale())
	for i in keys.size():
		var rect: Rect2 = r[keys[i]]
		expect(size_box.encloses(rect),label + ": offscreen " + str(keys[i]))
		for j in range(i):
			expect(not rect.intersects(r[keys[j]]), label + ": overlap " + str(keys[i]) + "/" + str(keys[j]))

func _run() -> void:
	root.size = Vector2i(1040,468)
	Input.use_accumulated_input = false
	road = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	touch = road.android_touch
	if touch == null or touch.m4_actions == null or touch.m4_walk == null:
		push_error("Missing M4 touch entry point")
		quit(1)
		return
	tap("launch")
	await process_frame
	expect(road.driving,"touch start")
	if touch.layout().has("wheel"):
		expect(true,"wheel retained")
	else:
		expect(touch.layout().has("left") and touch.layout().has("right"),"button steering retained")
	road.sim.assist = false
	check_layout("driving")
	for pair in [[10,"gas"],[11,"clutch"],[12,"hand"]]:
		finger(pair[0],at(pair[1]),true)
	expect(touch._held("clutch") and touch._held("hand") and touch._held("gas"),"manual controls independently held")
	tap("m4_more",15,true)
	expect(not touch.more_open,"cancelled More ignored")
	tap("m4_more",15)
	expect(touch.more_open and not touch._held("gas") and not touch._held("clutch") and not touch._held("hand"),"modal clears inputs")
	expect(not touch.layout().has("gas"),"through-taps cannot accelerate")
	for i in 3:
		check_layout("controls page %d" % i)
		tap("more_next",15)
	tap("m4_close",15)
	expect(not touch.more_open and touch.layout().has("gas"),"back to driving")
	tap("m4_more",15)
	touch.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await process_frame
	expect(not road.driving and not touch.more_open and touch.fingers.is_empty(),"background from actions clears all inputs")
	expect(touch.walk_movement() == Vector2.ZERO and not touch.walk_interacting(),"no hidden walking input")
	tap("launch")
	await process_frame
	road.sim.running = false
	road.sim.engine = 0.0
	road.kit.crank = 0
	tap("pause")
	await process_frame
	tap("launch")
	await process_frame
	expect(road.driving and road.kit.crank <= 0.0 and not road.sim.running,"pause/resume engine-off does not crank again")
	if errors.is_empty():
		print("GHATLINE_ANDROID_M4_TOUCH_SHELL_OK ",checks)
	quit(0 if errors.is_empty() else 1)
