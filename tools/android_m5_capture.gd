extends SceneTree
## M4/M5 matched GL Compatibility frames, not on-device performance evidence.
## Capture the same route, cameras, quality and weather from both revisions.

const SIZE := Vector2i(1040, 468)
const SHOTS := {
	"spawn": ["val_sera", 0.0, "Clear", 15.0],
	"hamlet": ["val_sera", 89.0, "Clear", 15.0],
	"bend": ["val_sera", 545.0, "Clear", 15.0],
	"ridge": ["val_sera", 925.0, "Clear", 15.0],
	"summit": ["val_sera", 4890.0, "Clear", 15.0],
	"bend-rain": ["val_sera", 545.0, "Rain", 16.0],
	"lago": ["lago_bruma", 865.0, "Clear", 18.5],
	"vetro": ["col_vetro", 1240.0, "Clear", 15.0],
}
const SEED_VALUE := 310326

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	printerr("GHATLINE_ANDROID_M5_CAPTURE_FAILED: ", reason)
	quit(1)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var edition := ""
	var dest := ""
	for arg in args:
		if arg.begins_with("--edition="):
			edition = arg.trim_prefix("--edition=")
		if arg.begins_with("--capture-dir="):
			dest = arg.trim_prefix("--capture-dir=")
	if not args.has("--android-m4") or edition not in ["M4", "M5"] or not dest.is_absolute_path():
		_fail("Use --android-m4, an --edition=M4 or M5 label, and --capture-dir=/absolute/directory.")
		return
	if DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_fail("Use a graphical GL Compatibility display; headless/dummy frames are not valid evidence.")
		return
	if DirAccess.make_dir_recursive_absolute(dest) != OK:
		_fail("Cannot create output directory.")
		return
	seed(SEED_VALUE)
	root.size = SIZE
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	if not road.android_drive or road.android_touch == null or road.selected_vehicle != "kaveri":
		_fail("Expected the actual mobile overlay and Kaveri driving scene.")
		return
	if not road.has_method("android_m4_enabled") or not road.call("android_m4_enabled"):
		_fail("M4 requested on a game without the M4 path.")
		return
	if not road.select_region("val_sera"):
		_fail("Could not select the reference region.")
		return
	road.android_touch.quality = 1
	road.android_touch.steering_mode = 0
	road.apply_android_graphics(1)
	road.weather.set_day_length(0.0)
	road.weather.set_preset("Clear", true)
	road.weather.set_hour(15.0)
	road._refresh_climate()
	road.start()
	road.set_physics_process(false)
	road.set_traffic_density(0)
	for scene_id: String in SHOTS:
		var spec: Array = SHOTS[scene_id]
		if road.Alps.region_id != spec[0]:
			road.handle(KEY_ESCAPE)
			if not road.select_region(str(spec[0])):
				_fail("Could not select region for " + scene_id)
				return
			road.start()
		road.weather.set_day_length(0.0)
		if not road.weather.set_preset(str(spec[2]), true):
			_fail("Invalid weather preset for " + scene_id)
			return
		road.weather.set_hour(float(spec[3]))
		road._refresh_climate()
		var station: float = spec[1]
		road.place(station, false)
		# Same legal lane and road-relative heading on both revisions.
		var lane: Vector3 = road.Alps.right(station) * 1.65
		road.sim.position += lane
		road.body.position += lane
		road.body.reset_physics_interpolation()
		if not road.driving or not road.android_touch.is_visible_in_tree() or not road.terrain.active.has(floori(station / road.Alps.CELL)):
			_fail("Reference route, mobile HUD or driving mode unavailable.")
			return
		if road.cockpit:
			road.handle(KEY_C) # Cockpit -> bonnet -> chase.
			road.handle(KEY_C)
		var views: Array[Image] = []
		for view in ["chase", "cockpit"]:
			if view == "cockpit":
				road.handle(KEY_C)
			var cam: Camera3D = road.camera
			if bool(road.cockpit) != (view == "cockpit") or bool(road.bonnet) or root.get_camera_3d() != cam:
				_fail("Incorrect production camera: " + view)
				return
			cam.reset_physics_interpolation()
			for i in 4:
				await process_frame
				await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if frame == null or frame.is_empty() or frame.get_size() != SIZE:
				_fail("Missing 1040x468 framebuffer: " + view)
				return
			var lo := 1.0
			var hi := 0.0
			# Check the center world area, not just contrasting HUD controls.
			for y in range(90, 345, 12):
				for x in range(270, 771, 16):
					var l := frame.get_pixel(x, y).get_luminance()
					lo = minf(lo, l)
					hi = maxf(hi, l)
			if hi - lo < 0.08:
				_fail("Uniform world framebuffer: " + view)
				return
			frame.convert(Image.FORMAT_RGB8)
			var path := dest.path_join(scene_id + "-" + view + ".png")
			if frame.save_png(path) != OK:
				_fail("Cannot save " + path)
				return
			var check := Image.new()
			if check.load(path) != OK or check.get_size() != SIZE:
				_fail("PNG could not be decoded at the expected size: " + path)
				return
			check.convert(Image.FORMAT_RGB8)
			if check.get_data() != frame.get_data():
				_fail("PNG contents differ from the framebuffer: " + path)
				return
			views.append(check)
			print("GHATLINE_ANDROID_M5_FRAME ", view, " | station=", station, " hour=", spec[3], " fov=", cam.fov, " px=", SIZE, " tier=Balanced")
		if views[0].get_data() == views[1].get_data():
			_fail("Camera switch produced duplicate frames.")
			return
	road.queue_free()
	await process_frame
	await process_frame
	print("GHATLINE_ANDROID_M5_CAPTURE_OK 16 ", edition, " ", RenderingServer.get_video_adapter_name())
	quit(0)
