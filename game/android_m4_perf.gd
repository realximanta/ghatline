extends Button
## Opt-in, offline frame pacing recorder. Attach as the last child of the mobile
## stop book. The windows performance collector is reused, not its presets.
const Samples = preload("res://m13_perf_samples.gd")
const REPORT := "user://android-m4-last-frame-test.json"
const WARMUP_US := 3_000_000
const TIER := ["Eco", "Balanced", "Detail"]
enum Phase { OFF, ARMED, DRIVING }
var phase := Phase.OFF
var road: Node
var report_path := REPORT
var result := {}
var _samples
var _begin := 0
var _prev := 0
var _poll := 0
var _finger := -1
var _details := Label.new()
var _context := {}

func setup(scene: Node) -> void:
	road = scene

func _ready() -> void:
	name = "M4FrameTest"
	text = "Record frame test"
	tooltip_text = "Opt in before driving; pause for the frame-time result."
	add_theme_font_size_override("font_size", 15)
	pressed.connect(_toggle)
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_theme_font_size_override("font_size", 13)
	_details.add_theme_constant_override("outline_size",4)
	add_child(_details)
	get_parent().resized.connect(_place)
	_place()
	set_process(false)
	_load_report()

func _place() -> void:
	var parent_size: Vector2 = get_parent_control().size
	var zoom := maxf(0.1, minf(parent_size.x / 640.0, parent_size.y / 360.0))
	scale = Vector2.ONE * zoom
	position = Vector2(12.0,16.0)*zoom
	size = Vector2(minf(185.0, parent_size.x/zoom*0.37),43.0)
	_details.position = Vector2(0,48)
	_details.size = Vector2(size.x+6,136)

func _toggle() -> void:
	if road == null or road.driving: return
	if phase == Phase.ARMED:
		phase = Phase.OFF
		text = "Record frame test"
		_show_result()
		set_process(false)
	elif phase == Phase.OFF:
		phase = Phase.ARMED
		text = "Cancel frame test"
		_details.text = "Start your drive, then pause for results."
		set_process(true)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or road == null or road.driving: return
	if event is InputEventScreenTouch:
		var inside := get_global_rect().has_point(event.position)
		if event.pressed and not event.canceled and inside and _finger < 0:
			_finger = event.index
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if inside and not event.canceled: _toggle()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _finger:
		if not get_global_rect().has_point(event.position): _finger = -1
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finger = -1
		if phase == Phase.DRIVING: _finish("background")
		elif phase == Phase.ARMED: _toggle()

func _process(_delta: float) -> void:
	if road == null: return
	observe(Time.get_ticks_usec(), bool(road.driving))

func observe(now: int, driving: bool) -> void:
	if phase == Phase.ARMED and driving:
		phase = Phase.DRIVING
		_samples = Samples.new()
		_begin = now
		_prev = 0
		_poll = now
		_context = {
			"quality": TIER[clampi(int(road.android_quality),0,2)],
			"region": str(road.Alps.region_id), "mode": str(road.mode_id),
			"vehicle": str(road.selected_vehicle), "renderer":RenderingServer.get_current_rendering_method(),
			"build": "Android M4", "physics_hz":Engine.physics_ticks_per_second,
			"viewport":str(get_viewport().get_visible_rect().size),
			"frame_cap":Engine.max_fps
		}
	if phase != Phase.DRIVING: return
	if not driving:
		_finish("paused")
		return
	if now-_begin < WARMUP_US: return
	if _prev != 0 and now > _prev:
		_samples.add(float(now-_prev)/1000.0,0.0,0.0,0.0)
	_prev = now
	if now-_poll >= 1_000_000:
		_poll=now
		_samples.static_peak = maxi(_samples.static_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	if _samples.frames.size() >= Samples.CAP: _finish("sample limit")

func _finish(reason: String) -> void:
	phase = Phase.OFF
	set_process(false)
	text = "Record frame test"
	if _samples == null or _samples.frames.is_empty():
		_details.text = "No samples yet. Drive past the 3-second warm-up."
		return
	var summary: Dictionary = _samples.summary()
	result = {"context": _context, "end_reason":reason,
		"frame_interval_ms":summary.frame_interval_ms,"over_50_ms":summary.frames_over_50ms,
		"peak_engine_static_bytes":summary.peak_engine_static_bytes,
		"warmup_s":3, "memory_note":"Godot engine static memory only, not process/GPU/device RAM. Null if unavailable.",
		"timing_note":"Monotonic interval between process frames, not GPU render time or panel presentation."}
	_samples=null
	var file := FileAccess.open(report_path,FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(result))
	_show_result()
	if file == null: _details.text += "\nCould not save on device."

func _load_report() -> void:
	if not FileAccess.file_exists(report_path): return
	var f := FileAccess.open(report_path,FileAccess.READ)
	if f == null or f.get_length()>12_288: return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is not Dictionary or data.get("frame_interval_ms") is not Dictionary or data.get("context") is not Dictionary: return
	for k in ["samples","p50","p95","p99"]:
		if typeof(data.frame_interval_ms.get(k)) not in [TYPE_INT,TYPE_FLOAT]: return
	if typeof(data.get("over_50_ms")) not in [TYPE_INT,TYPE_FLOAT]: return
	result = data
	_show_result()

func _show_result() -> void:
	if result.is_empty():
		_details.text=""
		return
	var q: Dictionary = result.frame_interval_ms
	_details.text = "%s · %d frames\np50 %.1f / p95 %.1f ms\np99 %.1f ms · %d over 50 ms\n30 FPS budget: 33.3 ms" % [str(result.context.get("quality","")),int(q.samples),float(q.p50),float(q.p95),float(q.p99),int(result.over_50_ms)]
	var mem: Variant = result.get("peak_engine_static_bytes")
	if typeof(mem) in [TYPE_FLOAT,TYPE_INT] and float(mem)>0:
		_details.text += "\n%.0f MiB engine memory¹" % (float(mem)/1048576.)
		_details.text += "\n¹Not total app or device RAM."
