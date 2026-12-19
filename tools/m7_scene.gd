extends SceneTree
const DT := 1.0/60.0
const Alps := preload("res://alps.gd")
const Ford := preload("res://m7_offroad.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL " + name)
func run() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.start()
	scene.set_traffic_density(0)
	scene.handle(KEY_K)
	scene.mechanical.battery_soc = 0.0
	scene.handle(KEY_I)
	check(scene.kit.crank == 0.0 and not scene.sim.running,"dead battery blocks actual starter")
	scene.place(380)
	scene.sim.position += Alps.right(380) * 12.0
	scene.nav.update(scene.sim,0.0,false)
	check(scene.nav.near_pump,"petrol station accepts service")
	scene.tyres.impact(0,17.0)
	check(scene.tyres.punctured[0],"hard impact punctures correct wheel")
	scene._service_tick(1.0,true)
	scene._service_tick(1.0,false)
	check(scene.service_progress == 0.0 and scene.tyres.punctured[0],"release aborts partial service")
	for i in 130:
		scene._service_tick(DT,true)
	check(not scene.tyres.punctured[0] and scene.mechanical.can_start(),"service repairs tyre and replenishes battery")
	var charged: float = scene.mechanical.battery_soc
	scene.handle(KEY_I)
	check(scene.kit.crank > 0 and scene.mechanical.battery_soc < charged,"accepted starter consumes battery")
	var spent: float = scene.mechanical.battery_soc
	scene.handle(KEY_I)
	check(scene.mechanical.battery_soc == spent,"held/repeated starter does not double-charge")
	scene.handle(KEY_K)
	scene.place(Ford.FORD_STATION,true)
	scene.sim.position += Alps.right(Ford.FORD_STATION) * 2.0
	scene.sim.running = true
	scene.sim.engine = 95.0
	for i in 300:
		scene._physics_process(DT)
	check(scene.ford.flooded and not scene.sim.running,"deep optional ford stalls actual engine")
	scene.handle(KEY_I)
	check(scene.kit.crank == 0.0,"submerged engine cannot restart")
	scene.handle(KEY_R)
	check(not scene.ford.flooded and scene.ford.water_depth == 0.0,"road recovery clears ford but preserves mechanical system")
	print("M7 scene: %d/%d checks" % [checks-failures,checks])
	if failures == 0:
		print("GHATLINE_M7_SCENE_PASS")
	quit(0 if failures == 0 else 1)
