extends SceneTree
## godot --headless --path game --script ../tools/m7_offroad_test.gd
const Ford := preload("res://m7_offroad.gd")
const Alps := preload("res://alps.gd")
const Cell := preload("res://cell.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)

func _initialize() -> void:
	var s := Ford.FORD_STATION
	var center := Alps.spur(s)
	var shallow := Ford.depth_at(s, center - 2.0)
	var deep := Ford.depth_at(s, center + 2.0)
	check(center > 75.0 and shallow < Ford.INTAKE_HEIGHT and deep > Ford.INTAKE_HEIGHT, "authored ford has shallow and floodable lines on optional gravel spur")
	var from_world := Alps.point(s, center - 2.0)
	var world_s := Alps.station(from_world)
	check(absf(Ford.depth_at(world_s, Alps.offset_at(from_world, world_s)) - shallow) < 0.001, "sample real Val Sera coordinates")
	var cell := Cell.new()
	cell.build(floori(s / Alps.CELL))
	var clear_path := true
	for at in range(int(s) - 32, int(s) + 33):
		for lane in [-2.0, 2.0]:
			var where := Alps.point(at, Alps.spur(at) + lane)
			for obstacle in cell.solids:
				var diff: Vector3 = where - obstacle[0]
				diff.y = 0.0
				if diff.length() < float(obstacle[1]) + 1.0:
					clear_path = false
	check(clear_path, "both crossing lines clear the actual streamed obstacles")
	var dry_main := true
	for i in range(0, int(Alps.LENGTH)):
		for ofs in [-4.0, 0.0, 4.0]:
			if Ford.depth_at(i, ofs) != 0.0:
				dry_main = false
	check(dry_main, "every main-road station and both edges remain dry")
	for boundary in [s - Ford.FORD_HALF_LENGTH, s + Ford.FORD_HALF_LENGTH]:
		check(Ford.depth_at(boundary, Alps.spur(boundary)) == 0.0, "approach meets land continuously")
	check(Ford.depth_at(s, center - Ford.FORD_HALF_WIDTH) == 0.0 and Ford.depth_at(s, center + Ford.FORD_HALF_WIDTH) == 0.0, "both outer banks dry")
	check(Ford.depth_at(s, center, 0.0) == 0.0 and is_equal_approx(Ford.depth_at(s, center, 0.5), Ford.depth_at(s, center) * 0.5), "configurable level")
	check(Ford.depth_at(INF, center) == 0.0 and Ford.depth_at(s, NAN) == 0.0, "invalid sample safe")
	var m := Ford.new()
	m.step(1, 0.0, 20.0, true)
	check(m.grip_multiplier == 1.0 and m.drag_mps2 == 0.0 and m.flood_exposure == 0.0, "new/dry dynamics neutral")
	m.step(0.1, shallow, 2.0, true)
	var gentle := m.drag_mps2
	m.step(0.1, shallow, -4.0, true)
	check(is_equal_approx(gentle * 4.0, m.drag_mps2), "reverse opposes motion with quadratic drag")
	m.step(0.1, deep, 4.0, false)
	check(m.drag_mps2 > gentle * 4 and m.grip_multiplier < 1.0 and m.grip_multiplier > 0.0, "deeper water increases resistance and reduces effective grip")
	check(move_toward(-0.01, 0.0, m.drag_mps2 * 0.1) == 0.0, "integration cannot reverse a stopped car")
	m.step(2, deep, 0.0, false)
	check(m.drag_mps2 == 0.0 and not m.flooded, "stopped engine does not inhale water")
	for direction in [-1.0, 1.0]:
		m.recover()
		for i in range(601):
			var location: float = s + direction * (float(i) * 0.1 - 30.0)
			m.step(0.05, Ford.depth_at(location, Alps.spur(location) - 2.0), direction * 2.0, true)
		check(not m.flooded and m.flood_exposure == 0.0, "a full shallow crossing remains driveable in either direction")
	m.recover()
	for i in 30:
		m.step(0.05, deep, 0.0, true)
	check(not m.flooded and m.flood_exposure > 0.0, "deep water builds intake exposure, not instant failure")
	var partial := m.flood_exposure
	m.step(0.25, 0.0, 0.0, true)
	check(m.flood_exposure < partial, "before flooding, brief exposure drains")
	m.step(3.0, deep, 0.0, true)
	check(m.flooded and m.dry_remaining == Ford.DRY_SECONDS, "continued submerged intake floods engine")
	m.step(99.0, deep, 0.0, false)
	check(m.flooded and m.dry_remaining == Ford.DRY_SECONDS, "engine-off wait under water cannot clear flood")
	m.step(9.0, 0.0, 0.0, false)
	var remaining := m.dry_remaining
	m.step(0.0, 0.0, 0.0, false)
	m.step(-1.0, 0.0, 0.0, false)
	m.step(INF, 0.0, 0.0, false)
	m.step(9.0, NAN, 0.0, false)
	check(m.flooded and remaining > 0 and m.dry_remaining == remaining, "pause and invalid samples cannot dry engine")
	m.step(0.1, deep, 0.0, false)
	check(m.dry_remaining == Ford.DRY_SECONDS, "re-immersion resets dry-out timer")
	m.step(Ford.DRY_SECONDS, 0.0, 0.0, false)
	check(not m.flooded and m.flood_exposure == 0.0 and m.dry_remaining == 0.0, "dry on land permits restart")
	var fine := Ford.new()
	var coarse := Ford.new()
	for i in 120:
		fine.step(1.0/120.0, deep, 1.0, true)
	coarse.step(1.0, deep, 1.0, true)
	check(is_equal_approx(fine.flood_exposure, coarse.flood_exposure), "time-step-independent intake dose")
	check(m.assisted_throttle(0.8, true, 2.0, 0.9) == 0.8, "FWD assist defaults off")
	m.traction_assist = true
	check(m.assisted_throttle(0.8, false, 2.0, 0.9) == 0.8 and m.assisted_throttle(0.8, true, 10.0, 1.0) == 0.8, "aid neutral on asphalt and at road speeds")
	check(m.assisted_throttle(0.8, true, 2.0, 0.02) == 0.8 and m.assisted_throttle(0.8, true, -2.0, -0.9) < 0.8, "aid trims only low-speed front wheelspin, including reverse")
	m.step(4.0, deep, 2.0, true)
	m.recover()
	check(not m.flooded and m.dry_remaining == 0.0 and m.grip_multiplier == 1.0 and m.water_depth == 0.0 and m.traction_assist, "tow or service clears water state, keeps driver choice")
	print("M7 offroad: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
