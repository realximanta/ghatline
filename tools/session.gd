extends SceneTree

func _initialize() -> void:
	verify.call_deferred()

func key(scene, code) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	scene._unhandled_key_input(event)

func verify() -> void:
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.menu.visible or scene.driving:
		quit(1)
		return
	for i in 3:
		scene.menu.resize(i)
		if root.content_scale_size != scene.menu.resolutions[i]:
			quit(2)
			return
	scene.menu.launch.pressed.emit()
	key(scene, KEY_C)
	if not scene.cockpit or not scene.hud.visible:
		quit(3)
		return
	scene.sim.speed = 10
	key(scene, KEY_ESCAPE)
	var origin = scene.sim.position
	await physics_frame
	await physics_frame
	if scene.sim.position != origin or scene.driving:
		quit(4)
		return
	key(scene, KEY_ESCAPE)
	await physics_frame
	await physics_frame
	if scene.sim.position.z >= origin.z:
		quit(5)
		return
	key(scene, KEY_R)
	if scene.sim.speed != 0 or scene.sim.position != Vector3.ZERO:
		quit(6)
		return
	print("SESSION_PASS")
	quit()
