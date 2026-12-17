extends SceneTree
var failed := false

func _initialize() -> void:
	verify.call_deferred()

func expect(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)
	else:
		print("PASS ",what)

func verify() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.start()
	var kit = scene.kit
	var sim = scene.sim
	expect(not sim.running and sim.rpm==0,"cold start")
	scene.handle(KEY_C)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(40,452)
	scene.cluster._gui_input(click)
	for i in 90:
		scene._physics_process(1.0/60)
	expect(sim.running and sim.rpm>800,"click starter to idle")
	for code in [KEY_Z,KEY_J,KEY_L,KEY_L,KEY_G]:
		scene.handle(code)
	scene._physics_process(1.0/60)
	expect(kit.wiper==1 and kit.sweep>0 and kit.signal_dir==-1,"wiper and indicator")
	expect(kit.lights==2 and kit.beam.visible and kit.horn_time>0,"beam and horn command")
	expect(kit.horn.stream.data.size()==44100 and kit.motor.stream.data!=kit.horn.stream.data,"separate synthesized buffers")
	scene.handle(KEY_O)
	scene.handle(KEY_U)
	for i in 75:
		scene._physics_process(1.0/60)
	expect(scene.door.rotation.y>1 and scene.glass.position.y<0.61,"driver door and window")
	scene.handle(KEY_V)
	scene.handle(KEY_F4)
	expect(kit.signal_dir==2 and kit.mirrors[0].size.x==320,"hazard and high mirror resolution")
	scene.handle(KEY_F4)
	expect(kit.quality==0,"mirror disable")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	scene._input(pad)
	expect(scene.bonnet and not scene.cockpit,"controller bonnet view")
	scene.handle(KEY_C)
	expect(not scene.bonnet and not scene.cockpit and scene.camera.position.z>0,"return to chase")
	var gas := InputEventKey.new()
	gas.keycode = scene.action_keys[0]
	gas.pressed = true
	Input.parse_input_event(gas)
	Input.flush_buffered_events()
	for i in 180:
		scene._physics_process(1.0/60)
	gas = gas.duplicate()
	gas.pressed = false
	Input.parse_input_event(gas)
	Input.flush_buffered_events()
	expect(sim.speed>5 and kit.odometer>5,"throttle and distance")
	scene.handle(KEY_0)
	scene.handle(KEY_K)
	for i in 360:
		scene._physics_process(1.0/60)
	expect(not sim.running and sim.rpm<1,"ignition shutdown")
	print("COCKPIT_FAILED" if failed else "COCKPIT_PASS")
	quit(1 if failed else 0)
