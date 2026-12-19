extends SceneTree
## Acceptance at the pass.tscn boundary. No replacement controller, passenger or
## input mapper. Teleport ONLY between route fixtures; never assign actor state.
const A := preload("res://alps.gd")
const DT := 1.0/60.0
var checks := 0
var failures := 0
var boards := []
var drops := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> bool:
	checks += 1
	if ok:
		print("PASS M8 ", what)
	else:
		failures += 1
		push_error("M8 scene: " + what)
	return ok

func tick(scene, frames := 1) -> void:
	for i in frames:
		scene._physics_process(DT)
		scene._process(DT)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(scene, code: Key) -> void:
	# This is the same non-echo event entry used by the shipped keyboard UI.
	# Held inputs go through Input, separately, just as in tools/m6.gd.
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	scene._unhandled_key_input(event)

func held_move(scene, code: Key, frames: int) -> void:
	key(code, true)
	tick(scene, frames)
	key(code, false)

func exit_parked(scene) -> void:
	key(scene.action_keys[5], true)
	tap(scene, KEY_P)
	key(scene.action_keys[5], false)
	tick(scene)

func driver_view(scene) -> bool:
	return scene.get_viewport().get_camera_3d() == scene.camera and scene.camera.current

func foot_view(scene) -> bool:
	var active: Camera3D = scene.get_viewport().get_camera_3d()
	return (active != null and active.current and
		active.global_position.distance_to(scene.walker.eye_position()) < 0.25)

func place_near_stop(scene, idx: int) -> void:
	# Fixture is one car-length from the actual physical marker, not at a magic
	# origin or with a test-only passenger override. Dashboard actions are real.
	var world: Vector3 = scene.passengers.stop_position(idx)
	var station := A.station(world)
	scene.place(station)
	scene.sim.position = world - Vector3(3.0, 0.0, -1.32).rotated(Vector3.UP,scene.sim.yaw)
	# The vehicle solver owns planar position; world altitude belongs to the renderer.
	scene.sim.position.y = 0.0
	scene.sim.speed = 0.0
	scene.sim.lateral = 0.0
	scene.sim.yaw_rate = 0.0
	scene.sim.omega.fill(0.0)
	tick(scene, 1)

func run() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	var names := []
	for prop in scene.get_property_list():
		names.append(String(prop.name))
	for prop in ["walker","passengers","mechanical","tyres","ford"]:
		if not check(names.has(prop), "shipped scene contains " + prop):
			await finish(scene)
			return
	check(scene.menu.visible and not scene.driving, "cold boot opens menu")
	scene.menu.launch.pressed.emit()
	scene.set_traffic_density(0)
	scene.weather.set_day_length(1440.0)
	# Test helper parks the cold, engine-off car in a clear area. No gameplay
	# state is restored between exit and entry, or between passenger stops.
	scene.place(70.0)
	tap(scene, KEY_K)
	tap(scene, KEY_0)
	tap(scene, KEY_C)
	tick(scene, 2)
	check(scene.driving and scene.cockpit and driver_view(scene), "actual Start and C enter cockpit")
	scene.sim.speed = 3.5
	key(scene.action_keys[5], true)
	tap(scene, KEY_P)
	key(scene.action_keys[5], false)
	check(not scene.walker.on_foot and driver_view(scene), "exit denied while moving, even with H")
	scene.sim.speed = 0.0
	scene.sim.omega.fill(0.0)
	tap(scene, KEY_P)
	check(not scene.walker.on_foot, "exit denied at rest without parking brake")
	# Sentinels distinguish maintaining the active car from recreating or
	# implicitly servicing it on mode switches. These are not balance targets.
	scene.mechanical.wear = 0.27
	scene.tyres.wear[0] = 0.34
	scene.nav.fuel = 11.75
	tap(scene, KEY_L)
	var parked_soc: float = scene.mechanical.battery_soc
	var sim_id: int = scene.sim.get_instance_id()
	var old_gear: int = scene.sim.gear
	var old_fines: int = scene.enforcement.total_fines
	var old_pos: Vector3 = scene.sim.position
	exit_parked(scene)
	if not check(scene.walker.on_foot and foot_view(scene), "H + P exits at foot-eye camera"):
		await finish(scene)
		return
	var landing: Vector3 = scene.walker.position
	var walk_hour: float = scene.weather.hour
	tap(scene, KEY_E)
	tap(scene, KEY_I)
	tap(scene, KEY_R)
	held_move(scene, scene.action_keys[0], 100)
	var advanced: Vector3 = scene.walker.position
	check(advanced.distance_to(landing) > 2.1 and foot_view(scene), "W walks away; rendered camera follows body")
	check(absf(scene.weather.hour-walk_hour) > 0.00001, "world clock continues on foot; parking is not a global pause")
	check(not scene.sim.running and scene.kit.crank == 0.0 and scene.sim.gear == old_gear and scene.sim.throttle < 0.001, "walking and I/E do not ignite, shift or accelerate the parked car")
	check(scene.sim.position.distance_to(old_pos) < 0.04 and absf(scene.sim.speed) < 0.02 and scene.sim.get_instance_id() == sim_id, "absent-driver car neither rolls nor resets with R")
	check(scene.kit.lights > 0 and scene.mechanical.battery_soc < parked_soc, "parked car keeps its lights and electrical load with engine off")
	check(scene.enforcement.total_fines == old_fines and is_equal_approx(scene.nav.fuel,11.75), "walking causes no car fine or fuel expenditure")
	tap(scene, KEY_P)
	check(scene.walker.on_foot, "remote reentry denied when away from the driver's door")
	tap(scene, KEY_F)
	check(scene.passengers.seated_count() == 0, "interaction away from a stop does not board anybody")
	tap(scene, KEY_ESCAPE)
	var pause_at: Vector3 = scene.walker.position
	var pause_hour: float = scene.weather.hour
	tap(scene, KEY_P)
	tap(scene, KEY_F)
	held_move(scene, scene.action_keys[0], 60)
	check(not scene.driving and scene.menu.visible and scene.walker.on_foot and scene.walker.position.is_equal_approx(pause_at) and is_equal_approx(scene.weather.hour,pause_hour), "pause freezes actor/time, ignores P/F and held movement")
	scene.menu.launch.pressed.emit()
	held_move(scene, scene.action_keys[1], 100)
	check(scene.walker.position.distance_to(landing) < 0.20, "S walks back to the actual exit point")
	tap(scene, KEY_P)
	tick(scene)
	if not check(not scene.walker.on_foot and scene.cockpit and driver_view(scene), "P at the door restores original cockpit camera"):
		await finish(scene)
		return
	check(scene.sim.get_instance_id() == sim_id and is_equal_approx(scene.mechanical.wear,0.27) and is_equal_approx(scene.tyres.wear[0],0.34) and is_equal_approx(scene.nav.fuel,11.75), "M7 engine/tyre condition and fuel survive the round trip")
	# Exercise interacting, boarding, a genuine driver/foot handover, and
	# alighting in one uninterrupted session. Only the long transit is skipped.
	scene.passengers.boarded.connect(func(rider, stop): boards.append([rider,stop]))
	scene.passengers.alighted.connect(func(rider, stop): drops.append([rider,stop]))
	place_near_stop(scene, 0)
	tap(scene, KEY_F)
	check(boards.is_empty() and scene.passengers.seated_count() == 0, "cannot board remotely from the driver's seat")
	exit_parked(scene)
	tap(scene, KEY_F)
	if not check(scene.walker.on_foot and boards.size() == 1 and scene.passengers.seated_count() == 1, "local F boards a real rider at Larch village"):
		await finish(scene)
		return
	tap(scene, KEY_P)
	tick(scene)
	check(not scene.walker.on_foot and scene.passengers.seated_count() == 1 and scene.body.get_node_or_null("SeatedPassenger") != null, "actual passenger mesh stays seated on driver reentry")
	tap(scene, KEY_0)
	tap(scene, KEY_I)
	tick(scene, 100)
	tap(scene, KEY_1)
	var departed: Vector3 = scene.sim.position
	held_move(scene,scene.action_keys[0],100)
	check(scene.sim.running and scene.sim.position.distance_to(departed) > 0.5 and scene.passengers.seated_count() == 1, "W drives the car with the same rider aboard")
	tap(scene, KEY_K)
	tap(scene, KEY_0)
	place_near_stop(scene, 1)
	check(scene.passengers.seated_count() == 1 and drops.is_empty(), "arrival alone does not finish the passenger trip")
	exit_parked(scene)
	tap(scene, KEY_F)
	check(scene.walker.on_foot and drops.size() == 1 and scene.passengers.seated_count() == 0 and scene.body.get_node_or_null("SeatedPassenger") == null, "local F drops rider at Larch petrol")
	if drops.size() == 1:
		check(drops[0][0] == boards[0][0] and drops[0][1] != boards[0][1], "same rider completes the trip at a different stop")
	tap(scene, KEY_P)
	tick(scene)
	check(not scene.walker.on_foot and driver_view(scene), "driver can continue the trip after drop-off")
	# The passenger pullout is on the verge. Use the actual pump forecourt for
	# independent fuel interaction rather than treating every drop-off as a pump.
	scene.place(389.0)
	scene.sim.position += A.right(389.0)*12.0
	scene.sim.speed = 0.0
	scene.sim.lateral = 0.0
	scene.sim.yaw_rate = 0.0
	tick(scene)
	exit_parked(scene)
	var fuel_before: float = scene.nav.fuel
	key(KEY_F,true)
	tap(scene,KEY_F)
	tick(scene,45)
	key(KEY_F,false)
	tick(scene)
	check(scene.walker.on_foot and scene.walk_notice.contains("Fuel pump") and scene.nav.fuel > fuel_before+0.5,
		"on-foot refuel works at the actual pump with the car stopped and off")
	var fuel_after: float = scene.nav.fuel
	tick(scene,30)
	check(is_equal_approx(scene.nav.fuel,fuel_after),"releasing F cancels on-foot refuel")
	await finish(scene)

func finish(scene) -> void:
	# Let the dummy audio server release its playback before freeing the scene.
	if scene.driving:
		tap(scene, KEY_ESCAPE)
	await create_timer(0.22,true,false,true).timeout
	scene.free()
	await create_timer(0.22,true,false,true).timeout
	print("M8 scene: ", checks-failures, "/", checks, " checks")
	print("GHATLINE_M8_SCENE_PASS" if failures == 0 else "GHATLINE_M8_SCENE_FAILED")
	quit(0 if failures == 0 else 1)
