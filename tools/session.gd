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
	var recovery_station := preload("res://alps.gd").station(scene.sim.position)
	key(scene, KEY_R)
	if scene.sim.speed != 0 or scene.sim.position.distance_to(scene.Alps.point(recovery_station))>0.01:
		quit(6)
		return
	key(scene, KEY_M)
	if scene.sim.assist:
		quit(7)
		return
	for i in 90:
		scene.sim.step(1.0/60,0,1,0)
	if scene.sim.running:
		quit(8)
		return
	for i in 90:
		scene.sim.step(1.0/60,0,1,0,1,true)
	key(scene, KEY_B)
	if scene.sim.gear != -1 or not scene.sim.running:
		quit(9)
		return
	key(scene, KEY_1)
	key(scene, KEY_F6)
	if not scene.sim.record:
		quit(10)
		return
	var path: String = scene.sim.record.get_path()
	for i in 180:
		scene.sim.step(1.0/60,1,0,0)
		scene.sim.log_tick()
	key(scene, KEY_F6)
	var csv := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	if scene.sim.speed < 5 or csv.size()!=61 or csv[1].split(",").size()!=20:
		quit(11)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	scene.sim.position = scene.Alps.point(600)
	scene.Alps.sample(scene.sim)
	if scene.sim.surface != "Wet":
		quit(12)
		return
	print("SESSION_PASS")
	quit()
