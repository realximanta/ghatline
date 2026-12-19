extends SceneTree
const FFB = preload("res://m12_feedback.gd")
var failures := 0
var count := 0
func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr(label)

func _initialize() -> void:
	var f = FFB.new()
	check(not f.active, "default off")
	check(not f.arm(-1), "no device")
	check(not f.active, "no device cannot arm")
	check(FFB.force_target(1,0,1,1,PI/2,1) == 0, "stationary")
	check(FFB.force_target(1,25,1,0,0,0) == 0, "zero gain")
	check(FFB.force_target(0.5,25,1,0,0,1) < 0 and FFB.force_target(-0.5,25,1,0,0,1) > 0, "restoring force")
	check(absf(FFB.force_target(0.5,25,0.3,0,0,1)) < absf(FFB.force_target(0.5,25,1,0,0,1)), "reduced grip")
	check(FFB.force_target(0,25,1,1,PI/2,1) > 0 and FFB.force_target(0,25,1,0,PI/2,1) == 0, "road texture")
	for steer in [-999., -1., 0., 1., 999.]:
		for speed in [-90., 0., 2., 90.]:
			for gain in [-2., 0.25, 1., 10.]:
				check(absf(FFB.force_target(steer,speed,9,3,PI/2,gain)) <= FFB.LIMIT, "hard ceiling")
	for bad in [NAN, INF, -INF]:
		check(FFB.force_target(0,30,1,0,0,bad) == 0, "nonfinite gain")
		check(FFB.force_target(bad,30,1,0,0,1) == 0, "nonfinite steer")
	f.stop()
	f.tick(0.016,true,1,1.0,25,1,0)
	check(not f.active, "no automatic rearm")
	if failures == 0:
		print("GHATLINE_M12_FEEDBACK_PASS ", count)
	quit(0 if failures == 0 else 1)
