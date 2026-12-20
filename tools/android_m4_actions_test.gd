extends SceneTree
const Actions := preload("res://android_m4_touch_actions.gd")
var total := 0
var issues := 0
func ck(yes: bool, why: String) -> void:
	total += 1
	if not yes:
		issues += 1
		push_error(why)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	var c: Control = road.android_touch
	if c == null:
		push_error("Run this check on mobile path -- --android-m4.")
		quit(1)
		return
	var actions := Actions.new()
	actions.release(c,"hazard")
	ck(road.kit.signal_dir == 0, "Paused taps cannot toggle indicators")
	road.start()
	var ranges := [Vector2(640,360),Vector2(800,360),Vector2(520,360)]
	var layout_ok := true
	for page in 3:
		actions.page = page
		for screen in ranges:
			var regions := actions.layout(screen.x, screen.y)
			var rects := regions.values()
			for i in rects.size():
				var rect: Rect2 = rects[i]
				if rect.position.y < 52 or not Rect2(Vector2.ZERO,screen).encloses(rect) or rect.size.y < 40.0:
					layout_ok = false
				for j in range(i + 1,rects.size()):
					if rect.intersects(rects[j]):
						layout_ok = false
	ck(layout_ok,"Actions do not overlap and fit three logical viewports")
	actions.page = 0
	actions.release(c,"hazard")
	ck(road.kit.signal_dir == 2, "Hazard reaches actual equipment")
	actions.release(c,"left_signal")
	ck(road.kit.signal_dir == -1, "Left replaces hazards")
	actions.release(c,"right_signal")
	ck(road.kit.signal_dir == 1,"Right replaces left")
	for i in 3:
		actions.release(c,"wiper")
		ck(road.kit.wiper == (i+1)%3,"Windows wiper cycles off/low/high")
	actions.release(c,"window")
	ck(road.kit.glass_down, "Window operates live equipment")
	road.sim.speed = 3.0
	actions.release(c,"door")
	ck(not road.kit.door_open, "No opening door at speed")
	road.sim.speed = 0.0
	actions.release(c,"door")
	ck(road.kit.door_open,"Door opens at rest")
	actions.release(c,"horn")
	ck(road.kit.horn_time == 0,"Horn release does not accidentally latch")
	actions.release(c,"more_next")
	ck(actions.page==1 and actions.layout(640,360).has("clutch"),"Drivetrain actions page")
	var previous: bool = road.sim.assist
	actions.release(c,"clutch_mode")
	ck(road.sim.assist != previous,"Existing clutch-assist toggles")
	actions.release(c,"four_wheel")
	ck(not road.sim.four_wheel,"Transfer case is not added to the Kaveri")
	actions.release(c,"gear_neutral")
	ck(road.sim.gear==0,"Neutral control reaches the real transmission")
	actions.release(c,"more_next")
	ck(actions.page==2 and actions.layout(640,360).has("hand"),"Exit and hold handbrake share a page")
	actions.release(c,"gps")
	ck(road.nav.mode==1,"Existing navigation view cycles")
	actions.release(c,"more_next")
	actions.release(c,"more_prev")
	ck(actions.page==2,"Page wraps both ways")
	road.handle(KEY_ESCAPE)
	actions.release(c,"lamp_mode")
	ck(road.kit.lights==0,"Pause safely rejects cabin controls")
	road.queue_free()
	await process_frame
	if issues == 0:
		print("GHATLINE_ANDROID_M4_ACTIONS_OK ", total)
	quit(1 if issues else 0)
