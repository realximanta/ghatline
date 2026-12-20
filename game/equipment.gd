extends Node3D
# Switches and low-cost vehicle outputs. Simulation owns crankshaft state.
var lights := 0
var signal_dir := 0
var wiper := 0
var sweep := 0.0
var clock := 0.0
var flash := false
var crank := 0.0
var horn_time := 0.0
var odometer := 0.0
var beam := SpotLight3D.new()
var indicators := []
var use_stock_motor := true
var mobile_lamp_emission := false
var motor := AudioStreamPlayer3D.new()
var horn := AudioStreamPlayer3D.new()
var lamps := []
var mirrors := []
var quality := 1
var render_tick := 0
var door_open := false
var glass_down := false
var seat := 0.0

func sound(is_horn: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(stream.mix_rate*2)
	for i in stream.mix_rate:
		var a := TAU*i/stream.mix_rate
		# Three-cylinder four-stroke firing at 2400 rpm, with crank harmonics.
		var sample := 0.37*sin(60*a)+0.21*sin(120*a+0.5)+0.15*sin(180*a)+0.08*sin(300*a)+0.04*sin(40*a)
		if is_horn:
			sample = 0.36*sin(410*a)+0.35*sin(510*a)+0.10*sin(820*a)
		bytes.encode_s16(i*2,int(sample*30000))
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.mix_rate
	return stream

func lamp(pos: Vector3, width: float) -> StandardMaterial3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width,0.105,0.042)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	node.mesh = mesh
	add_child(node)
	node.position = pos
	return mat

func _ready() -> void:
	for side in [-1,1]:
		indicators.append(lamp(Vector3(side*0.73,0.69,0.907),0.14))
		indicators.append(lamp(Vector3(side*0.74,0.65,-2.86),0.13))
		lamps.append(lamp(Vector3(side*0.47,0.65,-2.86),0.38))
		lamps.append(lamp(Vector3(side*0.60,0.805,0.91),0.22))
	add_child(beam)
	beam.position = Vector3(0,0.72,-2.95)
	beam.shadow_enabled = false
	beam.visible = false
	for player in [motor,horn]:
		add_child(player)
		player.position = Vector3(0,0.7,-2.45)
		player.unit_size = 5.0
		player.stream = sound(player==horn)
	for side in [0,-1,1]:
		var view := SubViewport.new()
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.disable_3d = false
		add_child(view)
		var camera := Camera3D.new()
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		view.add_child(camera)
		camera.fov = 39 if side==0 else 47
		camera.far = 165
		camera.current = true
		mirrors.append(view)
	set_quality(1)

func set_quality(value: int) -> void:
	quality = value
	render_tick = 0
	for i in mirrors.size():
		var view: SubViewport = mirrors[i]
		view.size = (Vector2i(160,48) if i==0 else Vector2i(96,56))*maxi(1,value)
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func rear_views() -> void:
	if quality==0:
		return
	if render_tick==0:
		for i in 3:
			refresh(i)
		render_tick += 1
		return
	render_tick += 1
	# Stagger views. Low updates each camera once per six rendered frames.
	if quality==1 and render_tick%2!=0:
		return
	var index := int(render_tick/(3-quality))%3
	refresh(index)

func refresh(index: int) -> void:
	var side: int = [0,-1,1][index]
	var view: SubViewport = mirrors[index]
	var camera: Camera3D = view.get_child(0)
	camera.global_transform = global_transform * Transform3D(Basis(Vector3.UP,PI+side*0.23),Vector3(side*1.01,1.24,1.02 if side==0 else -1.42))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

var start_allowed := Callable()

func command(key: int, sim) -> void:
	match key:
		KEY_O:
			if absf(sim.speed)<0.15:
				door_open = not door_open
		KEY_U: glass_down = not glass_down
		KEY_K:
			sim.running = false
			crank = 0
		KEY_I:
			if not sim.running and crank <= 0.0 and (not start_allowed.is_valid() or start_allowed.call()):
				crank = 0.85
		KEY_L: lights = (lights+1)%3
		KEY_Z: signal_dir = 0 if signal_dir==-1 else -1
		KEY_X: signal_dir = 0 if signal_dir==1 else 1
		KEY_V: signal_dir = 0 if signal_dir==2 else 2
		KEY_J: wiper = (wiper+1)%3
		KEY_G: horn_time = 0.36
		KEY_F4: set_quality((quality+1)%3)
		KEY_PAGEUP: seat = minf(0.09,seat+0.03)
		KEY_PAGEDOWN: seat = maxf(-0.07,seat-0.03)

func silence() -> void:
	motor.stop()
	horn.stop()

func update(dt: float, sim, brake: float, honking: bool) -> void:
	clock += dt
	flash = fmod(clock,0.74)<0.37
	crank = maxf(0,crank-dt)
	horn_time = maxf(0,horn_time-dt)
	odometer += absf(sim.speed)*dt
	if wiper>0:
		sweep = fmod(sweep+dt*(4.4 if wiper==1 else 7.8),TAU)
	else:
		sweep = move_toward(sweep,TAU if sweep>PI else 0.0,dt*6)
	for i in 4:
		var on := signal_dir==2 or signal_dir==(-1 if i<2 else 1)
		indicators[i].albedo_color = Color("ffb32a") if on and flash else Color("733920")
		if i%2==0:
			lamps[i].albedo_color = Color("fff3c9") if lights>0 else Color("647477")
		else:
			lamps[i].albedo_color = Color("ff2712") if brake>0 else Color("be1910" if lights>0 else "611716")
		if mobile_lamp_emission:
			var rear := i % 2 != 0
			lamps[i].emission_enabled = (lights > 0 or brake > 0.0) if rear else lights > 0
			lamps[i].emission = lamps[i].albedo_color
			lamps[i].emission_energy_multiplier = (1.65 if brake > 0.0 else 0.32) if rear else (1.25 if lights == 2 else 0.75)
	beam.visible = lights>0
	beam.spot_range = 56 if lights==2 else 26
	beam.spot_angle = 23 if lights==2 else 36
	beam.rotation.x = -0.065 if lights==2 else -0.15
	beam.light_energy = 12 if lights==2 else 6
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--capture"):
		return
	if use_stock_motor and (sim.running or crank>0):
		motor.pitch_scale = clampf(sim.rpm/2400.0,0.25,3.0)
		motor.volume_db = -13+6*sim.throttle
		if not motor.playing:
			motor.play()
	else:
		motor.stop()
	if honking or horn_time>0:
		if not horn.playing:
			horn.play()
	else:
		horn.stop()
