extends SceneTree
## Acceptance through the actual pass scene: choose with the same OptionButton
## as a player, use the shipped input handler and advance fixed physics ticks.
## Fixtures position cars, seed wear and create a known slip; they do not fake
## a passenger, a camera, a successful selection or a drive result.
const Alps := preload("res://alps.gd")
const Fleet := preload("res://m9_vehicles.gd")
const Ford := preload("res://m7_offroad.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var ids: Array[String] = []
var speeds: Array[float] = []
var tracks: Array[float] = []
var wheelbases: Array[float] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if ok:
		print("PASS M9 ", label)
	else:
		failures += 1
		push_error("M9 scene: " + label)
	return ok

func tick(scene, frames := 1) -> void:
	for i in frames:
		scene._physics_process(DT)
		scene._process(DT)

func hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(scene, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	scene._unhandled_key_input(event)

func choose(scene, index: int) -> void:
	# A GUI selection changes the displayed index before emitting the signal.
	scene.menu.vehicle_select.select(index)
	scene.menu.vehicle_select.item_selected.emit(index)

func at_rest(scene) -> void:
	scene.sim.speed = 0.0
	scene.sim.lateral = 0.0
	scene.sim.yaw_rate = 0.0
	scene.sim.omega.fill(0.0)

func exit_car(scene) -> void:
	hold(KEY_H,true)
	tap(scene,KEY_P)
	hold(KEY_H,false)
	tick(scene)

func driver_camera(scene) -> bool:
	return scene.camera.current and scene.get_viewport().get_camera_3d() == scene.camera

func place_at_stop(scene, i: int) -> void:
	var p: Vector3 = scene.passengers.stop_position(i)
	scene.place(Alps.station(p))
	# Leave the footprint adjacent to the roadside marker, pointing along the road.
	scene.sim.position = p-Vector3(3.0,0.0,-1.32).rotated(Vector3.UP,scene.sim.yaw)
	scene.sim.position.y = 0.0
	at_rest(scene)
	tick(scene)

func new_scene():
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	return scene

func dispose(scene) -> void:
	if scene.driving:
		tap(scene,KEY_ESCAPE)
	await create_timer(0.15,true,false,true).timeout
	scene.free()
	await create_timer(0.15,true,false,true).timeout

func sample_drive(index: int) -> void:
	var s = new_scene()
	choose(s,index)
	var id := String(s.sim.vehicle_id)
	var profile: Dictionary = Fleet.profile(id)
	ids.append(id)
	check(is_equal_approx(s.ford.vehicle_mass,profile.mass) and is_equal_approx(s.ford.intake_height,profile.intake_m)
		and is_equal_approx(s.nav.tank_capacity,profile.fuel_l) and is_equal_approx(s.tyres.cold_pressure_kpa,profile.tyre_kpa)
		and is_equal_approx(s.mechanical.battery_capacity_ah,profile.battery_ah), id + ": active M7 models use selected tank, battery, tyre and ford calibrations")
	check(s.menu.vehicle_select.selected == index and not s.sim.running,
		id + ": selecting from cold start leaves the engine off")
	s.menu.launch.pressed.emit()
	s.set_traffic_density(0)
	s.place(70.0)
	at_rest(s)
	check(s.driving and not s.menu.visible and s.cluster.sim == s.sim, id + ": Start binds the live vehicle to the cluster")
	tap(s,KEY_C)
	check(s.cockpit and driver_camera(s), id + ": C enters the driver camera")
	tap(s,KEY_C)
	check(s.bonnet and not s.cockpit and driver_camera(s), id + ": C enters bonnet view")
	tap(s,KEY_C)
	check(not s.bonnet and not s.cockpit and driver_camera(s), id + ": C restores chase view")
	check(s.wheels.size() == 4, id + ": four rendered wheel anchors are present")
	var wb: float = s.wheels[0].global_position.distance_to(s.wheels[2].global_position)
	var tr: float = s.wheels[0].global_position.distance_to(s.wheels[1].global_position)
	wheelbases.append(wb)
	tracks.append(tr)
	var physics_wb: float = absf(s.sim.x[0]-s.sim.x[2])
	var physics_tr: float = absf(s.sim.y[0]-s.sim.y[1])
	check(wb > 1.8 and tr > 1.1 and absf(wb-physics_wb)<0.02 and absf(tr-physics_tr)<0.02,
		id + ": wheelbase and track match the driven contact patches")
	tap(s,KEY_7)
	check(bool(s.sim.four_wheel) == (id == "satpura"), id + ": only Satpura can enter 4H")
	if id == "satpura":
		tap(s,KEY_7)
		check(not s.sim.four_wheel, "Satpura returns to road gearing at rest")
	tap(s,KEY_0)
	tap(s,KEY_I)
	tick(s,100)
	tap(s,KEY_1)
	var start: Vector3 = s.sim.position
	hold(KEY_W,true)
	tick(s,150)
	hold(KEY_W,false)
	var v: float = s.sim.speed
	if id == "satpura":
		tap(s,KEY_7)
		check(not s.sim.four_wheel, "moving Satpura cannot engage the transfer case")
	speeds.append(v)
	check(s.sim.running and s.sim.gear == 1 and v > 1.0 and s.sim.position.distance_to(start)>1.0,
		id + ": ignition, first gear and W produce travel")
	hold(KEY_A,true)
	tick(s,8)
	hold(KEY_A,false)
	var left: float = s.sim.rack
	hold(KEY_D,true)
	tick(s,24)
	hold(KEY_D,false)
	check(left > 0.01 and s.sim.rack < -0.01, id + ": A and D steer in opposite directions")
	var pre_brake: float = s.sim.speed
	hold(KEY_S,true)
	tick(s,18)
	hold(KEY_S,false)
	check(s.sim.speed < pre_brake-0.1, id + ": S reduces road speed")
	tap(s,KEY_R)
	check(String(s.sim.vehicle_id) == id and s.cluster.sim == s.sim, id + ": recovery keeps chosen car and cluster")
	print("M9 sample ",id," v@2.5s=",snappedf(v,0.01)," m/s wheelbase=",snappedf(wb,0.01)," m track=",snappedf(tr,0.01)," m")
	await dispose(s)

func per_car_and_guards(s, suv: int) -> void:
	var original: String = ids[0]
	var alternate: String = ids[suv]
	s.nav.fuel = 7.25
	s.mechanical.wear = 0.31
	s.mechanical.battery_soc = 0.73
	s.tyres.puncture(2)
	s.ford.traction_assist = true
	s.place(250.0)
	var parked: Vector3 = s.sim.position
	var heading: float = s.sim.yaw
	choose(s,suv)
	check(s.sim.vehicle_id == alternate and not s.tyres.punctured[2] and s.mechanical.wear < 0.1 and s.nav.fuel > 7.25,
		"new vehicle does not inherit first car’s puncture, engine wear or fuel")
	check(s.sim.position.is_equal_approx(parked) and is_equal_approx(s.sim.yaw,heading), "parked selection keeps route station and heading")
	s.mechanical.wear = 0.16
	s.nav.fuel = 14.5
	s.menu.launch.pressed.emit()
	tap(s,KEY_7)
	tap(s,KEY_ESCAPE)
	choose(s,0)
	check(s.sim.vehicle_id == original and is_equal_approx(s.nav.fuel,7.25) and is_equal_approx(s.mechanical.wear,0.31)
		and is_equal_approx(s.mechanical.battery_soc,0.73) and s.tyres.punctured[2] and s.ford.traction_assist,
		"return to original car restores fuel, wear, charge, puncture and traction aid")
	choose(s,suv)
	check(s.sim.vehicle_id == alternate and s.sim.four_wheel and is_equal_approx(s.mechanical.wear,0.16) and is_equal_approx(s.nav.fuel,14.5),
		"second car also retains its fuel, wear and selected transfer mode")
	check(not s.select_vehicle("unknown_fixture") and s.sim.vehicle_id == alternate, "unknown ID leaves active car unchanged")
	s.menu.launch.pressed.emit()
	check(not s.select_vehicle(original) and s.sim.vehicle_id == alternate, "cannot change car while controls are live")
	s.set_traffic_density(0)
	s.place(70.0)
	at_rest(s)
	tap(s,KEY_0)
	tap(s,KEY_I)
	tap(s,KEY_ESCAPE)
	check(not s.select_vehicle(original) and s.sim.vehicle_id == alternate, "cannot change car mid-crank from pause")
	s.menu.launch.pressed.emit()
	tick(s,100)
	tap(s,KEY_ESCAPE)
	check(s.sim.running and not s.select_vehicle(original), "cannot change car while engine runs in pause")
	s.menu.launch.pressed.emit()
	tap(s,KEY_K)
	s.sim.speed = 4.0 # Isolate movement guard; an engine-off coasting car is not parked.
	tap(s,KEY_ESCAPE)
	choose(s,0)
	check(s.sim.vehicle_id == alternate and s.menu.vehicle_select.selected == suv, "rejected UI switch while coasting restores displayed selection")
	at_rest(s)
	s.place(Ford.FORD_STATION,true)
	s.sim.position += Alps.right(Ford.FORD_STATION)*2.0
	s.menu.launch.pressed.emit()
	tick(s,2)
	tap(s,KEY_ESCAPE)
	at_rest(s)
	check(s.ford.water_depth > 0.1 and not s.select_vehicle(original) and s.sim.vehicle_id == alternate,
		"cannot escape a submerged engine by choosing another vehicle")
	s.menu.launch.pressed.emit()
	tap(s,KEY_K)
	place_at_stop(s,0)
	tap(s,KEY_C)
	exit_car(s)
	var old_eye: Vector3 = s.walker.eye_position()
	tap(s,KEY_ESCAPE)
	check(s.walker.on_foot and s.foot_camera.current and not s.select_vehicle(original), "paused on foot cannot replace the car")
	s.menu.launch.pressed.emit()
	hold(KEY_W,true)
	tick(s,12)
	hold(KEY_W,false)
	check(s.walker.eye_position().distance_to(old_eye)>0.10, "W moves the walking player beside the selected SUV")
	hold(KEY_S,true)
	tick(s,12)
	hold(KEY_S,false)
	tap(s,KEY_F)
	tap(s,KEY_P)
	tick(s)
	var seated := s.body.get_node_or_null("SeatedPassenger") as Node3D
	check(not s.walker.on_foot and s.cockpit and driver_camera(s) and s.passengers.seated_count() == 1 and is_instance_valid(seated),
		"a real rider boards the selected SUV and its driver returns to the cockpit")
	tap(s,KEY_ESCAPE)
	check(not s.select_vehicle(original) and s.sim.vehicle_id == alternate and s.passengers.seated_count() == 1,
		"paused, stopped, engine-off car with a rider cannot switch")
	s.menu.launch.pressed.emit()
	place_at_stop(s,1)
	exit_car(s)
	tap(s,KEY_F)
	tap(s,KEY_P)
	tick(s)
	check(not s.walker.on_foot and s.passengers.seated_count() == 0 and s.body.get_node_or_null("SeatedPassenger")==null,
		"same rider can alight at the genuine destination")
	tap(s,KEY_ESCAPE)
	at_rest(s)
	choose(s,0)
	check(s.sim.vehicle_id == original and s.tyres.punctured[2] and is_equal_approx(s.nav.fuel,7.25),
		"safe switching available again after drop-off, without repairing the previous car")

func run() -> void:
	var s = new_scene()
	if not check(s.has_method("select_vehicle") and s.menu.get("vehicle_select") is OptionButton, "shipped scene exposes the vehicle chooser"):
		await dispose(s)
		finish()
		return
	var picker: OptionButton = s.menu.vehicle_select
	check(s.menu.visible and picker.is_visible_in_tree() and not s.driving and picker.selected == 0, "fresh settings boot to default vehicle at the real menu")
	check(s.action_keys.slice(0,4)==[KEY_W,KEY_S,KEY_A,KEY_D], "original WASD defaults are unchanged")
	check(picker.focus_mode != Control.FOCUS_NONE and picker.focus_next != NodePath("") and picker.focus_previous != NodePath(""), "chooser has keyboard navigation in both directions")
	var fleet_size: int = picker.item_count
	if not check(fleet_size == 4, "cold start offers both hatchbacks, compact crossover and 4WD SUV"):
		await dispose(s)
		finish()
		return
	var default_id := String(s.sim.vehicle_id)
	await dispose(s)
	for i in fleet_size:
		await sample_drive(i)
	var unique := {}
	for id in ids:
		unique[id] = true
	check(ids == ["kaveri","nilgiri","satpura","konkan"] and ids[0] == default_id and unique.size() == fleet_size, "documented chooser order selects the four distinct simulation profiles")
	var differing := true
	for i in ids.size():
		for j in range(i+1,ids.size()):
			if absf(speeds[i]-speeds[j]) < 0.05:
				differing = false
	check(differing,"identical dry W input produces measurably different speed for every car")
	check(wheelbases.max()-wheelbases.min() > 0.12 and tracks.max()-tracks.min()>0.05,"collection changes rendered wheelbase and track, not just paint")
	s = new_scene()
	choose(s,0)
	await per_car_and_guards(s,2)
	await dispose(s)
	finish()

func finish() -> void:
	print("M9 scene: ",checks-failures,"/",checks," checks")
	print("GHATLINE_M9_SCENE_PASS" if failures==0 else "GHATLINE_M9_SCENE_FAILED")
	quit(0 if failures==0 else 1)
