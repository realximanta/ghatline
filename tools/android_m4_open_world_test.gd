extends SceneTree
## Real Android scene/viewport integration. Only the transit between fixture
## stops, dry/wet state and a wear sentinel are seeded; all passenger, fuel,
## service and pedal interactions enter through real InputEventScreenTouch.
## Use a fresh XDG_DATA_HOME (CI creates one per suite).
const A := preload("res://alps.gd")
const DT := 1.0 / 60.0
var scene
var touch
var checks := 0
var failures := 0
var board := []
var drop := []

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("Android M4 open world: " + label)
	return ok

func tick(n := 1) -> void:
	for i in n:
		scene._physics_process(DT)
		touch._process(DT)

func point(id: String) -> Vector2:
	if not touch.layout().has(id):
		expect(false,"missing visible touch region: " + id)
		return Vector2(-1000,-1000)
	return touch.layout()[id].get_center() * touch.ui_scale()

func screen(p: Vector2, down: bool, finger := 1, cancelled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = p
	event.pressed = down
	event.canceled = cancelled
	root.push_input(event, true)

func tap(id: String, finger := 1) -> void:
	var p := point(id)
	screen(p, true, finger)
	screen(p, false, finger)

func roadside() -> bool:
	if not touch.more_open: tap("m4_more")
	for i in 3:
		if touch.layout().has("exit_car"):
			return true
		tap("more_next")
	return expect(false, "Roadside page reachable")

func exit_car() -> void:
	if not roadside(): return
	var hand := point("hand")
	screen(hand,true,2)
	tap("exit_car",3)
	screen(hand,false,2)
	tick()

func park(s: float, offset := 0.0, stop := -1) -> void:
	scene.place(s)
	if stop >= 0:
		scene.sim.position = scene.passengers.stop_position(stop) - Vector3(3.0,0.0,-1.32).rotated(Vector3.UP,scene.sim.yaw)
		scene.sim.position.y = 0.0
	else:
		scene.sim.position += A.right(s)*offset
	scene.sim.speed = 0.0
	scene.sim.lateral = 0.0
	scene.sim.yaw_rate = 0.0
	scene.sim.omega.fill(0.0)
	tick()

func run() -> void:
	seed(84319)
	root.size = Vector2i(1040,468)
	scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	touch = scene.android_touch
	if not expect(touch != null and scene.android_m4_enabled(), "M4 Android scene required"):
		quit(1)
		return
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.start() # Garage/start buttons have their own entrypoint suite.
	scene.set_traffic_density(0)
	scene.weather.set_preset("Clear", true)
	scene.sim.running = false
	scene.sim.engine = 0
	scene.kit.crank = 0
	tick()
	scene.passengers.boarded.connect(func(rider, stop): board.append([rider,stop]))
	scene.passengers.alighted.connect(func(rider, stop): drop.append([rider,stop]))
	park(138.0,0,0)
	exit_car()
	if not expect(scene.walker.on_foot, "touch handbrake + Exit enters walking mode"):
		await finish()
		return
	tap("walk_interact")
	expect(board.size()==1 and scene.passengers.seated_count()==1,"touch boards a real Larch passenger")
	tap("walk_return")
	tick()
	expect(not scene.walker.on_foot and scene.passengers.seated_count()==1,"driver returns with passenger seated")
	park(389.0,0,1)
	expect(drop.is_empty(),"arrival alone never awards a completed trip")
	exit_car()
	tap("walk_interact")
	expect(drop.size()==1 and scene.passengers.seated_count()==0,"touch drops the passenger at real destination")
	if drop.size()==1 and board.size()==1:
		expect(drop[0][0]==board[0][0] and drop[0][1]!=board[0][1],"original rider travelled between distinct stops")
	tap("walk_return")
	tick()
	park(389.0,12.0)
	exit_car()
	if not expect(scene._on_foot_at_pump(),"parked inside pump forecourt"):
		await finish()
		return
	var at_pump := point("walk_interact")
	var initial: float = scene.nav.fuel
	screen(at_pump,true)
	tick(45)
	screen(at_pump,false)
	var topped: float = scene.nav.fuel
	expect(topped > initial+0.5,"on-foot fuel hold reaches vehicle tank")
	tick(20)
	expect(is_equal_approx(topped,scene.nav.fuel),"release terminates refuelling")
	tap("walk_return")
	tick()
	if not roadside():
		await finish()
		return
	scene.mechanical.wear = 0.45
	scene.tyres.wear[0] = 0.32
	var service := point("service")
	# Forecourt is sloped. Park physically, do not force zero car speed.
	var brake := point("hand")
	screen(brake,true,3)
	screen(service,true)
	tick(30)
	screen(service,false,1,true)
	tick()
	expect(scene.service_progress <= 0.0001 and scene.mechanical.wear>0.4,"cancelled short service does not repair")
	screen(service,true)
	tick(130)
	screen(service,false)
	screen(brake,false,3)
	expect(scene.mechanical.wear < 0.01 and scene.tyres.wear[0] < 0.01,"touch service repairs the actual car at the pump")
	tap("m4_close")
	# Compare dry vs wet at exactly the same paved location; this is an
	# integration fixture, not evidence of rendered raindrops or phone FPS.
	park(100.0)
	scene.weather.set_preset("Clear",true)
	tick(4)
	var dry: float = scene.sim.grip
	scene.weather.set_preset("Heavy Rain",true)
	tick(4)
	expect(scene.weather.wetness > 0.5 and scene.sim.grip < dry,"wet climate reaches real tyre-contact solver")
	scene.enforcement.enabled = true
	scene.set_traffic_density(1)
	var initial_fines: int = scene.enforcement.total_fines
	var previous_clock: float = scene.traffic.clock
	# Stationary scene fixture supplies a sustained speeding observation with
	# identical physical positions (no false STOP/light crossing), using the
	# real speed-limit classifier, traffic, signals, merge and fine pipeline.
	var station: float = A.station(scene.sim.position)
	scene.sim.speed = 32.0
	for i in 360:
		scene._step_roads(DT,scene.sim.position,station)
	expect(scene.traffic.clock > previous_clock and scene.traffic.density == 1,"AI clock and traffic stay active in the selected region")
	expect(scene.enforcement.total_fines > initial_fines and scene.enforcement.last_event.get("kind") == "speeding","real road rules charge a speeding fine with enforcement enabled")
	scene.sim.speed = 0.0
	await finish()

func finish() -> void:
	if scene.driving: scene.handle(KEY_ESCAPE)
	await create_timer(0.22,true,false,true).timeout
	scene.free()
	touch = null
	scene = null
	await create_timer(0.22,true,false,true).timeout
	print("GHATLINE_ANDROID_M4_OPEN_WORLD_OK ",checks) if failures==0 else print("GHATLINE_ANDROID_M4_OPEN_WORLD_FAILED ",failures,"/",checks)
	quit(0 if failures==0 else 1)
