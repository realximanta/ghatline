extends Node3D

const Motion = preload("res://motion.gd")
var sim := Motion.new()
var body := Node3D.new()
var camera := Camera3D.new()
var info := Label.new()
var batches := {}
var cockpit := false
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

func road_point(i: int) -> Vector3:
	return Vector3(26 * (1 - cos(i * 0.052)), 0, -i * 5)

func build_pass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4440
	block(Vector3(0,-0.15,-500), Vector3(600,0.2,1400), "829456")
	for i in range(-15, 225):
		var a := road_point(i)
		var b := road_point(i+1)
		var mid := (a+b)*0.5
		var angle := (b-a).signed_angle_to(Vector3.FORWARD,Vector3.DOWN)
		var right := Vector3.RIGHT.rotated(Vector3.UP,angle)
		block(mid,Vector3(9,0.04,a.distance_to(b)+0.1),"41494e",angle)
		if i % 2 == 0:
			block(mid+Vector3.UP*0.026,Vector3(0.12,0.01,3),"fff1ce",angle)
		for side in [-1,1]:
			block(mid+right*side*4.13+Vector3.UP*0.026,Vector3(0.11,0.01,5.25),"efede0",angle)
			if i % 3 == 0:
				var post: Vector3 = mid+right*side*5.0
				block(post+Vector3.UP*0.4,Vector3(0.16,0.9,0.16),"f8f3dc")
				block(post+Vector3.UP*0.68,Vector3(0.18,0.16,0.18),"252e33")
			var tree: Vector3 = mid+right*side*rng.randf_range(10,42)
			var h := rng.randf_range(3,10)
			block(tree+Vector3.UP,Vector3(0.45,2.1,0.45),"604837")
			for j in 3:
				var w := h*(0.39-0.09*j)
				block(tree+Vector3.UP*h*(0.35+j*0.21),Vector3(w,h*0.35,w),["18423b","24574a","36705a"][j],0.78)
	for i in range(-3,26):
		for side in [-1,1]:
			var base := Vector3(side*190+22,-12,-i*54)
			var h := rng.randf_range(64,145)
			for j in 2:
				var peak := CylinderMesh.new()
				peak.radial_segments = 7
				peak.top_radius = 0
				peak.bottom_radius = 1
				peak.height = 1
				var f := 1.0 if j == 0 else 0.29
				shape(self,peak,"667982" if j == 0 else "eef6fa",base+Vector3.UP*(h*(1-f/2)+j),Vector3(126,h,112)*f)
	bake()

func build_car() -> void:
	add_child(body)
	shape(body,BoxMesh.new(),"cb4c26",Vector3(0,0.57,-1),Vector3(1.65,0.66,3.68))
	shape(body,BoxMesh.new(),"1a303b",Vector3(0,1.13,-0.74),Vector3(1.51,0.57,2.62))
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
			body.get_child(-1).rotation.z = PI/2
	shape(body,BoxMesh.new(),"222c30",Vector3(0,0.33,0.87),Vector3(1.66,0.15,0.12))
	shape(body,BoxMesh.new(),"141f24",Vector3(0,0.95,0.62),Vector3(1.46,0.03,0.1))
	shape(body,BoxMesh.new(),"ff4333",Vector3(0,1.4,0.59),Vector3(0.52,0.045,0.03))
	for side in [-1,1]:
		shape(body,BoxMesh.new(),"d84522",Vector3(side*0.75,1.16,0.55),Vector3(0.12,0.58,0.12))
		shape(body,BoxMesh.new(),"141f24",Vector3(side*0.94,1.02,-1.73),Vector3(0.25,0.12,0.16))
	body.add_child(camera)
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
	camera.position = Vector3(0.34,1.21,-1.51) if cockpit else Vector3(0,3.1,6.3)
	camera.rotation.x = -0.06 if cockpit else -0.23
	camera.fov = 68 if cockpit else 56

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a3cde1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d9e9fc")
	env.ambient_light_energy = 0.52
	env.fog_enabled = true
	env.fog_density = 0.004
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

	add_child(menu)
	menu.drive.connect(start)
	hud.hide()
	if smoke:
		start()

func start() -> void:
	menu.hide()
	hud.show()
	driving = true

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		if event.keycode == KEY_ESCAPE:
			if driving:
				driving = false
				hud.hide()
				menu.show()
				menu.launch.text = "Resume drive     →"
				menu.launch.grab_focus()
			else:
				start()
			return
		if not driving:
			return
		if event.keycode == KEY_C:
			cockpit = not cockpit
			set_view()
		if event.keycode == KEY_R:
			reset()


func reset() -> void:
	sim = Motion.new()
	body.transform = Transform3D.IDENTITY
	body.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if not driving:
		return
	var drive := float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
	var steer := float(Input.is_key_pressed(KEY_A))-float(Input.is_key_pressed(KEY_D))
	if smoke:
		drive = 1
	ticks += 1
	sim.step(dt,drive,float(Input.is_key_pressed(KEY_SPACE)),steer)
	if sim.position.z < -1110 or sim.position.z > 65 or absf(sim.position.x)>90:
		reset()
	wheel.basis = Basis(Vector3.RIGHT,1.25) * Basis(Vector3.UP,sim.rack*12.0)
	body.position = sim.position
	body.rotation.y = sim.yaw
	if smoke and ticks == 180:
		print("GHATLINE_SMOKE ", body.position, " camera=", camera.current)
		get_tree().quit(0 if body.position.z < -12 and camera.current else 5)

func _process(delta: float) -> void:
	info.text = "GHATLINE    /    M1    •    KAVERI     /     ESC MENU\n%03d km/h    %d FPS    %.1f ms    %d draws\nW S  drive    A D  steer    Space  brake    C  view    R  reset" % [absf(sim.speed)*3.6,Engine.get_frames_per_second(),delta*1000,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if capture and Engine.get_process_frames() in [8,16,24]:
		var index := Engine.get_process_frames()
		var folder := OS.get_cmdline_user_args()[-1]
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(folder + "/view%d.png" % index)
		if result != OK or index == 24:
			get_tree().quit(result)
		elif index == 8:
			start()
		else:
			cockpit = true
			set_view()
