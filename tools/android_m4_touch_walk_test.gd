extends SceneTree
## Drives the walking adapter against the real pass, passenger and car objects.
## Use --android-m4, or --android-m3 to isolate this adapter before integration.
const Adapter := preload("res://android_m4_touch_walk.gd")
const A := preload("res://alps.gd")
var counts := Vector2i.ZERO

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, description: String) -> void:
	counts.x += 1
	if not ok:
		counts.y += 1
		push_error("Android M4 walk: " + description)

func settle_car(s, station: float, offset := 0.0) -> void:
	s.place(station)
	s.sim.position += A.right(station)*offset
	s.sim.speed = 0
	s.sim.lateral = 0
	s.sim.yaw_rate = 0
	s.sim.omega.fill(0.0)
	s._physics_process(1.0/60.0)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func exit_car(s) -> void:
	key(s.action_keys[5],true)
	s.handle(KEY_P)
	key(s.action_keys[5],false)

func tap(helper,c,id: String,rects: Dictionary,activate := true) -> void:
	helper.press(c,id,1,rects[id].get_center())
	helper.release(c,id,1,rects[id].get_center(),activate)

func run() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.size = Vector2i(1040,468)
	root.add_child(scene)
	await process_frame
	scene.start()
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.set_traffic_density(0)
	settle_car(scene,70)
	var c: Control = scene.android_touch
	if not c:
		verify(false,"Android scene required")
		quit(1)
		return
	var ui = Adapter.new()
	var rects: Dictionary = ui.layout(c.size.x / c.ui_scale(),c.size.y / c.ui_scale())
	for w in [500.0,640.0,800.0]:
		var boxes: Dictionary = ui.layout(w,360)
		for i in boxes:
			for j in boxes:
				if String(i) < String(j):
					verify(not (boxes[i] as Rect2).intersects(boxes[j]),"touch regions do not overlap: %s, %s" % [i,j])
	exit_car(scene)
	verify(scene.walker.on_foot,"exit through the real parked-car check")
	var p: Vector2 = rects.walk_stick.get_center()
	var q: Vector2 = rects.walk_look.get_center()
	ui.press(c,"walk_stick",2,p)
	ui.drag(c,"walk_stick",2,p + Vector2(1,0))
	verify(ui.movement() == Vector2.ZERO,"joystick dead zone")
	ui.drag(c,"walk_stick",2,p + Vector2(50,-100))
	var dir: Vector2 = ui.movement()
	verify(dir.x>0.2 and dir.y>0.7 and absf(dir.length()-1.0)<0.001,"diagonal capped to walking speed")
	ui.press(c,"walk_stick",8,p)
	ui.release(c,"walk_stick",8,p,true)
	verify(ui.movement().is_equal_approx(dir),"second finger cannot hijack or release active stick")
	var yaw: float = scene.walker.yaw
	ui.press(c,"walk_look",4,q)
	ui.drag(c,"walk_look",4,q+Vector2(30,-10))
	verify(scene.walker.yaw != yaw and scene.walker.pitch > 0 and dir.is_equal_approx(ui.movement()),"simultaneous look does not interrupt walking")
	verify(is_equal_approx(scene.foot_camera.rotation.x, scene.walker.pitch),"camera follows drag look")
	ui.release(c,"walk_look",4,q,true)
	verify(dir.is_equal_approx(ui.movement()),"releasing look preserves stick")
	var before: Vector3 = scene.walker.position
	for i in 20:
		scene.walker.step(1.0/60.0,ui.movement(),scene.sim,scene.terrain.active,scene._walk_blocked)
	verify(scene.walker.position.distance_to(before)>0.1,"stock collision-checked walker changes position")
	ui.release(c,"walk_stick",2,p,false)
	verify(ui.movement().is_zero_approx(),"cancelled touch stops walking")
	ui.press(c,"walk_stick",2,p+Vector2(40,0))
	ui.clear()
	verify(ui.movement().is_zero_approx() and not ui.interacting(),"pause/focus reset releases movement/interaction")
	tap(ui,c,"walk_return",rects,false)
	verify(scene.walker.on_foot,"cancelled return cannot enter the car")
	scene.walker.position = before # isolated close-to-door fixture
	tap(ui,c,"walk_return",rects)
	verify(not scene.walker.on_foot and scene.camera.current,"door interaction restores the same car camera")

	settle_car(scene,138.0)
	scene.sim.position = scene.passengers.stop_position(0) - Vector3(3.0,0,-1.32).rotated(Vector3.UP,scene.sim.yaw)
	scene.sim.position.y = 0
	scene._physics_process(1.0/60.0)
	exit_car(scene)
	verify(not ui._passenger_prompt(c).is_empty(),"rider is offered by real passenger system")
	tap(ui,c,"walk_interact",rects,false)
	verify(scene.passengers.seated_count()==0,"cancelled interaction cannot board passenger")
	ui.press(c,"walk_interact",1,rects.walk_interact.get_center())
	ui.drag(c,"walk_interact",1,Vector2.ZERO)
	ui.release(c,"walk_interact",1,rects.walk_interact.get_center(),true)
	verify(scene.passengers.seated_count()==0,"slide-off then return does not accidentally board")
	tap(ui,c,"walk_interact",rects)
	verify(scene.passengers.seated_count()==1 and not ui.interacting(),"tap boards real passenger without holding fuel")
	tap(ui,c,"walk_return",rects)
	verify(not scene.walker.on_foot,"reenter after boarding passenger")

	settle_car(scene,389.0,12.0)
	exit_car(scene)
	verify(scene._on_foot_at_pump(),"parked pump fixture")
	ui.press(c,"walk_interact",5,rects.walk_interact.get_center())
	verify(ui.interacting() and scene.walk_fuel_selected,"holding fuel selects stock pump interaction")
	ui.drag(c,"walk_interact",5,Vector2.ZERO)
	verify(not ui.interacting(),"sliding off stops refueling request")
	ui.release(c,"walk_interact",5,rects.walk_interact.get_center(),true)
	verify(not ui.interacting(),"release after cancellation does not restart fuel")
	if scene.driving:
		scene.handle(KEY_ESCAPE)
	await create_timer(0.22,true,false,true).timeout
	scene.free()
	await create_timer(0.22,true,false,true).timeout
	print("GHATLINE_ANDROID_M4_WALK_OK ",counts.x) if counts.y == 0 else print("GHATLINE_ANDROID_M4_WALK_FAILED ",counts)
	quit(0 if counts.y == 0 else 1)
