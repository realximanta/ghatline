extends Node3D

const Motion = preload("res://motion.gd")
var sim := Motion.new()
var wheels := {}
var wheel_angles := [0.0,0.0,0.0,0.0]
var brake_lamps := []
var body := Node3D.new()
var camera := Camera3D.new()
var info := Label.new()
var batches := {}
var cockpit := false
var bonnet := false
var kit := preload("res://equipment.gd").new()
var cluster := preload("res://cluster.gd").new()
var door := Node3D.new()
var glass: Node3D
var braking := 0.0
var pad := -1
var action_keys := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_H,KEY_Q,KEY_E]
var defaults := action_keys.duplicate()
var remap := -1
var ticks := 0
var menu := preload("res://menu.gd").new()
var hud := PanelContainer.new()
var wheel := MeshInstance3D.new()
var driving := false
var capture := OS.get_cmdline_user_args().has("--capture")
var smoke := OS.get_cmdline_user_args().has("--smoke")

func shape(parent: Node3D, mesh: Mesh, tint: String, p: Vector3, size: Vector3, angle := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	node.position = p
	node.scale = size
	node.rotation.y = angle

func block(p: Vector3, size: Vector3, tint: String, angle := 0.0) -> void:
	if not batches.has(tint):
		batches[tint] = []
	batches[tint].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(size), p))

func bake() -> void:
	for tint in batches:
		var group := MultiMeshInstance3D.new()
		var mesh: Mesh = BoxMesh.new()
		if tint in ["18423b","24574a","36705a"]:
			var crown := CylinderMesh.new()
			crown.radial_segments = 7
			crown.top_radius = 0
			crown.bottom_radius = 0.55
			crown.height = 1.6
			mesh = crown
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mesh.material = mat
		var data := MultiMesh.new()
		data.transform_format = MultiMesh.TRANSFORM_3D
		data.mesh = mesh
		data.instance_count = batches[tint].size()
		for i in data.instance_count:
			data.set_instance_transform(i, batches[tint][i])
		group.multimesh = data
		add_child(group)
	batches.clear()

func centerline(distance: float) -> float:
	return 26*(1-cos(distance*0.0104))

func road_point(i: int) -> Vector3:
	return Vector3(centerline(i*5.0), 0, -i * 5)

func build_pass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4440
	block(Vector3(0,-0.15,-1800), Vector3(600,0.2,3900), "829456")
	for i in range(-15, 735):
		var a := road_point(i)
		var b := road_point(i+1)
		var mid := (a+b)*0.5
		var angle := (b-a).signed_angle_to(Vector3.FORWARD,Vector3.DOWN)
		var right := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var wet: bool = posmod(i,240) in range(100,160)
		block(mid,Vector3(9,0.04,a.distance_to(b)+0.16),"273c48" if wet else "41494e",angle)
		block(mid-Vector3.UP*0.03,Vector3(10.3,0.035,5.25),"978f79",angle)
		if posmod(i,120)==48:
			block(a+Vector3.UP*0.035,Vector3(8,0.03,2.4),"bd914f",angle)
		if posmod(i,240) in range(100,160):
			for lane in [-1,1]:
				block(mid+right*lane*2+Vector3.UP*0.021,Vector3(0.55,0.003,4.8),"334a59",angle)
		if i % 2 == 0:
			block(mid+Vector3.UP*0.026,Vector3(0.12,0.01,3),"fff1ce",angle)
		for side in [-1,1]:
			block(mid+right*side*4.13+Vector3.UP*0.026,Vector3(0.11,0.01,5.25),"efede0",angle)
			if i % 3 == 0:
				var post: Vector3 = mid+right*side*5.0
				block(post+Vector3.UP*0.4,Vector3(0.16,0.9,0.16),"f8f3dc")
				block(post+Vector3.UP*0.68,Vector3(0.18,0.16,0.18),"252e33")
			if posmod(i,240) in range(66,96):
				if i%4 == 0:
					var home: Vector3 = mid+right*side*18
					block(home+Vector3.UP*2.2,Vector3(9,4.5,8),"e4c599",angle)
					block(home+Vector3.UP*4.7,Vector3(10,0.8,9),"773b2c",angle)
					block(home+Vector3.UP*5.4,Vector3(7,0.7,9),"9d5340",angle)
					for floor_i in [1.3,3.4]:
						for offset in [-2.7,0,2.7]:
							block(home-right*side*4.52+Vector3.UP*floor_i+Vector3.BACK.rotated(Vector3.UP,angle)*offset,Vector3(0.1,1.1,1.2),"263843",angle)
				continue
			var tree: Vector3 = mid+right*side*rng.randf_range(10,42)
			var h := rng.randf_range(3,10)
			block(tree+Vector3.UP,Vector3(0.45,2.1,0.45),"604837")
			var shade: Vector3 = tree + Vector3(1.4,0,1.0)
			block(shade-Vector3.UP*0.046,Vector3(h*0.52,0.005,h*0.28),"5d753f",-0.6)
			for j in 3:
				var w := h*(0.39-0.09*j)
				block(tree+Vector3.UP*h*(0.35+j*0.21),Vector3(w,h*0.35,w),["18423b","24574a","36705a"][j],0.78)
	build_ridges()
	bake()

func build_ridges() -> void:
	# Layered, faceted rock faces with a high snow band.
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	terrain.set_smooth_group(-1)
	var colors := ["536747","435f4e","637176","83919a","e3ebe9","fafafa"]
	for side in [-1,1]:
		var last := []
		for i in range(-18,211):
			var row := []
			var z := -i*20.0
			var ridge: float = 104+45*sin(i*0.37+side)+18*cos(i*0.8)+11*sin(2.3*i)
			for j in range(7):
				var t := j/6.0
				var span: float = 60.0+t*145+12*sin(0.36*i+j*0.5)
				row.append(Vector3(26+side*span,-2+ridge*pow(t,1.45),z))
				if j>0 and not last.is_empty():
					var face := [last[j-1],row[j-1],row[j],last[j-1],row[j],last[j]]
					if side < 0:
						face.reverse()
					for point in face:
						terrain.set_color(Color(colors[j-1]) if point.y<85 else Color("edf3f3"))
						terrain.add_vertex(point)
			last = row
	terrain.generate_normals()
	var rock := MeshInstance3D.new()
	rock.mesh = terrain.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rock.material_override = mat
	add_child(rock)

func build_car() -> void:
	add_child(body)
	# Separate driver door from the sill, bonnet and rear quarter.
	shape(body,BoxMesh.new(),"cb4c26",Vector3(0,0.57,0.085),Vector3(1.65,0.66,1.51))
	shape(body,BoxMesh.new(),"cb4c26",Vector3(0,0.57,-2.41),Vector3(1.65,0.66,0.86))
	shape(body,BoxMesh.new(),"222c30",Vector3(0,0.275,-1.32),Vector3(1.65,0.07,1.33))
	shape(body,BoxMesh.new(),"cb4c26",Vector3(-0.78,0.59,-1.32),Vector3(0.09,0.61,1.33))
	shape(body,BoxMesh.new(),"1a303b",Vector3(0,1.13,-0.04),Vector3(1.51,0.57,1.26))
	shape(body,BoxMesh.new(),"1a303b",Vector3(-0.75,1.13,-1.32),Vector3(0.03,0.57,1.33))
	shape(body,BoxMesh.new(),"20272f",Vector3(0,1.39,-1.32),Vector3(1.54,0.04,1.57))
	body.add_child(door)
	door.position = Vector3(0.78,0,-1.98)
	shape(door,BoxMesh.new(),"cb4c26",Vector3(0,0.605,0.65),Vector3(0.09,0.59,1.30))
	shape(door,BoxMesh.new(),"1e282c",Vector3(0.056,0.79,1.09),Vector3(0.025,0.036,0.21))
	shape(door,BoxMesh.new(),"1a303b",Vector3(-0.025,1.13,0.65),Vector3(0.025,0.53,1.3))
	glass = door.get_child(-1)
	var tint: StandardMaterial3D = glass.mesh.material
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(0.12,0.23,0.28,0.35)
	shape(body,BoxMesh.new(),"ea6031",Vector3(0,1.46,-0.74),Vector3(1.57,0.1,2.68))
	shape(body,BoxMesh.new(),"ffedc4",Vector3(0,0.55,0.85),Vector3(0.53,0.15,0.025))
	for side in [-1,1]:
		shape(body,BoxMesh.new(),"9a1422",Vector3(side*0.6,0.74,0.85),Vector3(0.37,0.19,0.045))
		for z in [0,-2.4]:
			var tyre := CylinderMesh.new()
			tyre.height = 0.19
			tyre.top_radius = 0.3
			tyre.bottom_radius = 0.3
			shape(body,tyre,"191d20",Vector3(side*0.77,0.32,z),Vector3.ONE)
			var index := (0 if z < 0 else 2) + (1 if side > 0 else 0)
			wheels[index] = body.get_child(-1)
			wheels[index].rotation.z = PI/2
			var cap := CylinderMesh.new()
			cap.height = 0.02
			cap.top_radius = 0.18
			cap.bottom_radius = 0.18
			shape(wheels[index],cap,"6b7374",Vector3(0,-side*0.095,0),Vector3.ONE)
			for spoke in 3:
				shape(wheels[index],BoxMesh.new(),"c6cbca",Vector3(0,-side*0.11,0),Vector3(0.32,0.015,0.038),spoke*PI/3)
	shape(body,BoxMesh.new(),"222c30",Vector3(0,0.33,0.87),Vector3(1.66,0.15,0.12))
	shape(body,BoxMesh.new(),"141f24",Vector3(0,0.95,0.62),Vector3(1.46,0.03,0.1))
	shape(body,BoxMesh.new(),"ff4333",Vector3(0,1.4,0.59),Vector3(0.52,0.045,0.03))
	for side in [-1,1]:
		shape(body,BoxMesh.new(),"d84522",Vector3(side*0.75,1.16,0.55),Vector3(0.12,0.58,0.12))
		shape(body,BoxMesh.new(),"141f24",Vector3(side*0.94,1.02,-1.73),Vector3(0.25,0.12,0.16))
	shape(body,BoxMesh.new(),"202c31",Vector3(0,1.51,0.47),Vector3(1.59,0.045,0.36))
	shape(body,BoxMesh.new(),"343a3a",Vector3(0,0.93,0.64),Vector3(0.36,0.045,0.08))
	shape(body,BoxMesh.new(),"d6dace",Vector3(0,0.765,0.861),Vector3(0.12,0.075,0.022))
	for side in [-1,1]:
		shape(body,BoxMesh.new(),"ff3213",Vector3(side*0.65,0.78,0.883),Vector3(0.29,0.063,0.018))
		brake_lamps.append(body.get_child(-1).mesh.material)
		shape(body,BoxMesh.new(),"ffb251",Vector3(side*0.73,0.69,0.883),Vector3(0.13,0.048,0.018))
		shape(body,BoxMesh.new(),"29333b",Vector3(side*0.775,1.15,-0.67),Vector3(0.055,0.55,0.1))
	for side in [-1,1]:
		shape(body,BoxMesh.new(),"182125",Vector3(side*0.64,0.42,0.922),Vector3(0.24,0.065,0.025))
		shape(body,BoxMesh.new(),"df2e21",Vector3(side*0.64,0.42,0.94),Vector3(0.15,0.028,0.015))
		shape(body,BoxMesh.new(),"242b2e",Vector3(side*0.78,0.23,0.17),Vector3(0.16,0.24,0.055))
	shape(body,BoxMesh.new(),"182125",Vector3(0.08,1.015,0.641),Vector3(0.68,0.026,0.024))
	body.get_child(-1).rotation.z = 0.12
	body.add_child(camera)
	body.add_child(kit)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.157
	rim.outer_radius = 0.18
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("22292c")
	rim.material = rubber
	wheel.mesh = rim
	wheel.rotation.x = 1.25
	wheel.position = Vector3(0.34,1.005,-1.98)
	body.add_child(wheel)
	shape(body,BoxMesh.new(),"22292c",Vector3(0,0.81,-2.13),Vector3(1.63,0.3,0.55))
	shape(wheel,BoxMesh.new(),"26343a",Vector3.ZERO,Vector3(0.32,0.055,0.05))
	shape(wheel,BoxMesh.new(),"1a252a",Vector3(0,0,0.07),Vector3(0.045,0.05,0.18))
	shape(body,BoxMesh.new(),"242929",Vector3(0,0.04,-1),Vector3(1.59,0.008,3.45))
	camera.far = 420
	set_view()

func set_view() -> void:
	camera.position = Vector3(0.34,1.21+kit.seat,-1.51) if cockpit else (Vector3(0,1.08,-2.3) if bonnet else Vector3(0,3.1,6.3))
	camera.rotation = Vector3(-0.06 if cockpit or bonnet else -0.23,0,0)
	camera.fov = 68 if cockpit else 56

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("377cae")
	atmosphere.sky_horizon_color = Color("e4ebdf")
	atmosphere.ground_horizon_color = Color("e4ebdf")
	env.sky.sky_material = atmosphere
	env.background_color = Color("a3cde1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d9e9fc")
	env.ambient_light_energy = 0.52
	env.fog_enabled = true
	env.fog_density = 0.0027
	env.fog_light_color = Color("bed3df")
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47,-38,0)
	add_child(sun)
	build_pass()
	build_car()
	var panel := hud
	add_child(panel)
	panel.position = Vector2(14,14)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("10231fee")
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",style)
	panel.add_child(info)
	info.add_theme_font_size_override("font_size",14)
	info.modulate = Color("fff4df")

	cluster.scene = self
	cluster.kit = kit
	cluster.sim = sim
	cluster.hide()
	add_child(cluster)
	add_child(menu)
	if not smoke and not capture:
		sim.running = false
		sim.engine = 0
	var config := ConfigFile.new()
	if config.load("user://controls.cfg")==OK:
		action_keys = config.get_value("keyboard","keys",defaults)
	menu.drive.connect(start)
	hud.hide()
	if smoke:
		start()

func start() -> void:
	menu.hide()
	hud.show()
	driving = true

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		var mapping := {JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_I,JOY_BUTTON_B:KEY_K,JOY_BUTTON_X:KEY_C,JOY_BUTTON_Y:KEY_B,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,JOY_BUTTON_DPAD_LEFT:KEY_Z,JOY_BUTTON_DPAD_RIGHT:KEY_X,JOY_BUTTON_DPAD_UP:KEY_L,JOY_BUTTON_DPAD_DOWN:KEY_J,JOY_BUTTON_BACK:KEY_R}
		if event.button_index in mapping and (driving or event.button_index==JOY_BUTTON_START):
			handle(mapping[event.button_index])
			get_viewport().set_input_as_handled()
	if driving and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera.rotation.y = clampf(camera.rotation.y-event.relative.x*0.004,-1.2,1.2)
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.004,-0.48,0.4)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
		set_view()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		if remap>=0:
			if event.keycode==KEY_ESCAPE:
				remap = -1
				action_keys = defaults.duplicate()
			elif event.keycode not in action_keys.slice(0,remap) and (event.keycode in defaults or event.keycode not in [KEY_O,KEY_U,KEY_M,KEY_C,KEY_B,KEY_R,KEY_I,KEY_K,KEY_L,KEY_J,KEY_Z,KEY_X,KEY_V,KEY_G,KEY_SPACE,KEY_F2,KEY_F4,KEY_F6,KEY_PAGEUP,KEY_PAGEDOWN,KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]):
				action_keys[remap] = event.keycode
				remap += 1
			if remap==8 or remap==-1:
				var config := ConfigFile.new()
				config.set_value("keyboard","keys",action_keys)
				config.save("user://controls.cfg")
				remap = -1
			return
		var index := action_keys.find(event.keycode)
		if index>=0:
			handle(defaults[index])
		elif event.keycode not in defaults:
			handle(event.keycode)

func handle(code: int) -> void:
	if code == KEY_ESCAPE:
		if driving:
			driving = false
			hud.hide()
			kit.silence()
			cluster.hide()
			menu.show()
			menu.launch.text = "Resume drive     →"
			menu.launch.grab_focus()
		else:
			start()
		return
	if not driving:
		return
	kit.command(code,sim)
	if code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		set_view()
	match code:
		KEY_F2: remap = 0
		KEY_M: sim.assist = not sim.assist
		KEY_F6: sim.toggle_log()
		KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: sim.select(code-KEY_0)
		KEY_B: sim.select(-1)
		KEY_Q: sim.select(sim.gear-1)
		KEY_E: sim.select(sim.gear+1)
	if code == KEY_C:
		var next_cockpit := not cockpit and not bonnet
		bonnet = cockpit
		cockpit = next_cockpit
		kit.render_tick = 0
		set_view()
	if code == KEY_R:
		reset()


func reset() -> void:
	var assisted := sim.assist
	if sim.record:
		sim.toggle_log()
	sim = Motion.new()
	cluster.sim = sim
	kit.crank = 0
	kit.signal_dir = 0
	kit.door_open = false
	sim.assist = assisted
	if not assisted:
		sim.gear = 0
	body.transform = Transform3D.IDENTITY
	body.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if not driving:
		return
	if remap>=0:
		kit.silence()
		return
	var pads := Input.get_connected_joypads()
	pad = -1 if pads.is_empty() else pads[0]
	var drive := float(Input.is_key_pressed(action_keys[0]))
	var steer := float(Input.is_key_pressed(action_keys[2]))-float(Input.is_key_pressed(action_keys[3]))
	if smoke:
		drive = 1
	ticks += 1
	var brake := float(Input.is_key_pressed(action_keys[1]) or Input.is_key_pressed(KEY_SPACE))
	var clutch := float(Input.is_key_pressed(action_keys[4]))
	var hand := Input.is_key_pressed(action_keys[5])
	if pad>=0:
		var axis := Input.get_joy_axis(pad,JOY_AXIS_LEFT_X)
		if absf(axis)>0.14:
			steer = -signf(axis)*(absf(axis)-0.14)/0.86
		drive = maxf(drive,Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake,Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT))
		hand = hand or Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_STICK)
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_STICK):
			clutch = 1
	braking = brake
	sim.update_surface(centerline(-sim.position.z))
	sim.step(dt,drive,brake,steer,clutch,kit.crank>0,hand)
	if absf(sim.speed)>0.2:
		kit.door_open = false
	door.rotation.y = move_toward(door.rotation.y,1.1 if kit.door_open else 0.0,dt*2.6)
	glass.position.y = move_toward(glass.position.y,0.59 if kit.glass_down else 1.13,dt*0.5)
	sim.log_tick()
	kit.update(dt,sim,brake,Input.is_key_pressed(KEY_G))
	for lamp in brake_lamps:
		lamp.albedo_color = Color(2.8,0.16,0.06) if brake>0 else Color("a32317")
	if sim.position.z < -3600 or sim.position.z > 65 or absf(sim.position.x)>90:
		reset()
	wheel.basis = Basis(Vector3.RIGHT,1.25) * Basis(Vector3.UP,sim.rack*12.0)
	body.position = sim.position
	body.rotation = Vector3(sim.pitch,sim.yaw,-sim.roll)
	body.position.y = sim.heave-sim.pitch*1.2
	for i in 4:
		var tire: Node3D = wheels[i]
		tire.position.y = 0.32+sim.compression[i]
		wheel_angles[i] = wrapf(wheel_angles[i]-sim.omega[i]*dt,-PI,PI)
		tire.basis = Basis(Vector3.UP,sim.steer[i])*Basis(Vector3.RIGHT,wheel_angles[i])*Basis(Vector3.FORWARD,-PI/2)
	if smoke and ticks == 180:
		print("GHATLINE_SMOKE ", body.position, " camera=", camera.current)
		get_tree().quit(0 if body.position.z < -8 and sim.rpm > 2500 and sim.running and camera.current else 5)

func _process(delta: float) -> void:
	cluster.visible = cockpit and driving and remap<0
	hud.visible = driving and not cluster.visible
	if cluster.visible:
		cluster.scale = get_viewport().get_visible_rect().size/Vector2(854,480)
		if DisplayServer.get_name()!="headless":
			kit.rear_views()
		cluster.queue_redraw()
	if remap>=0:
		info.text = "Press a key for " + ["gas","brake","left","right","clutch","handbrake","downshift","upshift"][remap] + "    Esc restores defaults"
		return
	var gear_name := ["R","N","1","2","3","4","5"][sim.gear+1] as String
	var mode := "Auto clutch" if sim.assist else "Manual"
	var status := "%04d rpm" % sim.rpm if sim.running else "I  START ENGINE"
	info.text = "%03d km/h    %s    %s    %s    %s%s\n%04d m   •   %d FPS   %.1f ms   %d draws    |    Esc menu" % [absf(sim.speed)*3.6,gear_name,status,mode,sim.surface,"   REC" if sim.record else "",maxf(0,-sim.position.z),Engine.get_frames_per_second(),delta*1000,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if absf(sim.speed)<1:
		info.text += "\n%s gas   %s brake   %s/%s steer   %s/%s shift   B reverse   C view\nM clutch mode   %s clutch   %s handbrake   F2 bind   R reset" % [OS.get_keycode_string(action_keys[0]),OS.get_keycode_string(action_keys[1]),OS.get_keycode_string(action_keys[2]),OS.get_keycode_string(action_keys[3]),OS.get_keycode_string(action_keys[6]),OS.get_keycode_string(action_keys[7]),OS.get_keycode_string(action_keys[4]),OS.get_keycode_string(action_keys[5])]
	if capture and Engine.get_process_frames() in [8,16,36,44,52]:
		var index := Engine.get_process_frames()
		var folder := OS.get_cmdline_user_args()[-1]
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(folder + "/view%d.png" % (index-12 if index>=36 else index))
		if result != OK or index == 52:
			get_tree().quit(result)
		elif index == 8:
			start()
		elif index == 16:
			cockpit = true
			kit.command(KEY_L,sim)
			set_view()
		else:
			cockpit = false
			set_view()
			var distance := 340.0 if index == 36 else 525.0
			sim.position = Vector3(centerline(distance),0,-distance)
			sim.yaw = -atan(0.2704*sin(distance*0.0104))
			body.transform = Transform3D(Basis(Vector3.UP,sim.yaw),sim.position)
			body.reset_physics_interpolation()
