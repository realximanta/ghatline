extends SceneTree
const A = preload("res://alps.gd")
const DT := 1.0/60.0
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
func region(s, i:int) -> void:
	s.menu.region_select.select(i)
	s.menu.region_select.item_selected.emit(i)
func rest(s) -> void:
	s.sim.running=false
	s.sim.engine=0
	s.sim.speed=0
	s.sim.lateral=0
	s.sim.yaw_rate=0
	s.sim.omega.fill(0)
	if s.driving: s.handle(KEY_ESCAPE)
func run() -> void:
	var s = load("res://pass.tscn").instantiate()
	root.add_child(s)
	s.set_process(false)
	s.set_physics_process(false)
	expect(A.region_id=="val_sera" and s.menu.region_select.item_count==3,"Default Val Sera plus two expansion choices")
	var old_origin:=A.point(0.0)
	var default_traffic:int=s.traffic.density
	s.menu.launch.pressed.emit()
	region(s,1)
	expect(A.region_id=="val_sera","Ignore region switch while driving")
	rest(s)
	s.sim.speed=4
	region(s,1)
	expect(A.region_id=="val_sera","Ignore region switch while rolling in pause")
	rest(s)
	for i in [1,2]:
		region(s,i)
		expect(A.region_id==s.REGION_IDS[i] and s.menu.region_select.selected==i,"Menu sets real region %d"%i)
		expect(s.sim.position.distance_to(old_origin)>150,"Region has distinct geometry")
		expect(s.terrain.active.size()>0 and s.terrain.active.size()<=9,"Fresh bounded stream")
		expect(s.traffic.density==0 and not s.road_signs.visible and not s.passengers.visible,"No stale Val Sera traffic, signs or riders")
		s.menu.launch.pressed.emit()
		s.handle(KEY_BRACKETRIGHT)
		var station:=float(A.pump_stations()[0])
		s.place(station)
		s.sim.position=A.point(station,11)
		var before:float=s.nav.fuel
		var key:=InputEventKey.new()
		key.keycode=KEY_F
		key.physical_keycode=KEY_F
		key.pressed=true
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		for k in 10: s._physics_process(DT)
		expect(s.nav.near_pump and s.nav.fuel>before,"Real F refuels in the local region")
		var release:=key.duplicate() as InputEventKey
		release.pressed=false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		rest(s)
	region(s,0)
	expect(A.region_id=="val_sera" and s.sim.position.distance_to(old_origin)<0.1,"Val Sera spawn returns unchanged")
	expect(s.traffic.density==default_traffic and s.road_signs.visible and s.passengers.visible,"Original signals, traffic and passengers restored")
	s.free()
	expect(A.region_id=="val_sera","No route global leaks at scene teardown")
	print("M11 scene: %d/%d checks"%[checks-failures,checks])
	if failures==0: print("GHATLINE_M11_SCENE_PASS")
	quit(int(failures>0))
