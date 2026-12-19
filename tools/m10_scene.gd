extends SceneTree
const Alps = preload("res://alps.gd")
var failures := 0
var count := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, why: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(why)

func choose(s, id: int) -> void:
	s.menu.mode_select.select(id)
	s.menu.mode_select.item_selected.emit(id)
	s.menu.launch.pressed.emit()

func park(s) -> void:
	s.sim.running = false
	s.sim.engine = 0
	s.sim.speed = 0
	s.sim.lateral = 0
	s.sim.yaw_rate = 0
	s.sim.omega.fill(0)
	if s.driving:
		s.handle(KEY_ESCAPE)

func run() -> void:
	var s = load("res://pass.tscn").instantiate()
	root.add_child(s)
	s.set_process(false)
	s.set_physics_process(false)
	expect(s.menu.mode_select.item_count == 5 and s.menu.mode_select.selected == 0,"Five modes in the real menu; Free Roam is default")
	s.menu.launch.pressed.emit()
	expect(s.driving and s.mode_id == "free_roam" and not s.career.active,"Free Roam starts without career costs")
	s.sim.speed = 4.0
	s.handle(KEY_ESCAPE)
	choose(s,1)
	expect(not s.driving and s.mode_id == "free_roam","Moving guard blocks swapping routes")
	park(s)
	s.menu.trip_select.select(1)
	choose(s,1)
	expect(s.driving and s.mode_id=="road_trip" and s.objectives.trip_id==1,"Real menu starts second itinerary")
	s._physics_process(1.0/60.0)
	s._process(1.0/60.0)
	expect(s.mode_hud.visible and s.mode_hud.text.contains("Bell"),"Road Trip goal appears in driving HUD")
	park(s)
	s.menu.launch.pressed.emit()
	expect(s.driving and s.objectives.trip_id==1,"Pause and resume do not reset selected trip")
	park(s)
	choose(s,2)
	expect(s.driving and s.mode_id=="off_road" and absf(Alps.station(s.sim.position)-2220.0)<0.1,"Off-road starts at real gravel fork")
	s.handle(KEY_R)
	expect(s.objectives.mode_id=="off_road","Recovery retains Off-road session")
	park(s)
	choose(s,3)
	expect(s.driving and s.career.active and s.enforcement.enabled,"Career uses live fines and wallet")
	var before: float=s.career.credits()
	s.place(380.0)
	s.sim.position = Alps.point(380.0,11.0)
	var fuel: float=s.nav.fuel
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var press:=InputEventKey.new()
	press.keycode=KEY_F
	press.physical_keycode=KEY_F
	press.pressed=true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	for i in 30: s._physics_process(1.0/60.0)
	var release := press.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	expect(s.nav.fuel>fuel and s.career.credits()<before,"Actual pump fill is billed in Career")
	park(s)
	s.menu.vehicle_select.select(1)
	s.menu.vehicle_select.item_selected.emit(1)
	expect(s.selected_vehicle=="kaveri" and s.menu.buy_vehicle.visible,"Unowned car is offered for purchase rather than assigned")
	choose(s,4)
	expect(s.driving and s.mode_id=="driving_school" and not s.career.active and s.school.lesson==0,"School launches the real learner circuit")
	s._process(1.0/60.0)
	expect(s.mode_hud.visible and not s.mode_hud.text.is_empty(),"Lesson HUD renders in the actual game")
	s.handle(KEY_R)
	expect(s.school.lesson==0 and not s.school.failed and absf(Alps.station(s.sim.position))<0.1,"Recovery restarts school at its approach")
	park(s)
	choose(s,0)
	expect(s.driving and s.mode_id=="free_roam" and not s.menu.enforcement_switch.disabled,"Free Roam regains optional fines")
	s.free()
	print("M10 scene: %d/%d checks" % [count-failures,count])
	if failures==0: print("GHATLINE_M10_SCENE_PASS")
	quit(int(failures>0))
