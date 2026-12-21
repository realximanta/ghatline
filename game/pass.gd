extends Node3D

const Motion = preload("res://motion.gd")
const Traffic = preload("res://traffic.gd")
const Junctions = preload("res://junctions.gd")
const SpeedLimits = preload("res://speed_limits.gd")
const Ford = preload("res://m7_offroad.gd")
var mechanical := preload("res://m7_powertrain.gd").new()
var tyres := preload("res://m7_tyres.gd").new()
var ford := Ford.new()
var service_progress := 0.0
var service_notice := ""
var service_timer := 0.0
var status_mechanical := Label.new()
const SERVICE_SECONDS := 2.0
const Fleet = preload("res://m9_vehicles.gd")
const M91Hatches = preload("res://m91_hatch_shells.gd")
const M91SUVs = preload("res://m91_suv_shells.gd")
const M91Wheels = preload("res://m91_wheel_mesh.gd")
const M91Cockpit = preload("res://m91_cockpit.gd")
const Modes = preload("res://m10_objectives.gd")
const Career = preload("res://m10_career.gd")
const School = preload("res://m10_school.gd")
const GAME_MODES := ["free_roam","road_trip","off_road","career","driving_school"]
const CREDIT_FILE := "user://m10_career.json"
var accessible := preload("res://m13_accessibility.gd").new()
var trip_store := preload("res://m13_trip_store.gd").new()
const M91Finish = preload("res://m91_vehicle_finish.gd")
const M91_DOOR_PIVOT := Vector3(0.78,0,-1.98)
const M91_GLASS_REST := Vector3(-0.025,1.13,0.65)
const Tones = preload("res://m9_engine_tones.gd")
var vehicle_profile := Fleet.profile("kaveri")
var vehicle_states := {}
var stock_motor: AudioStream
var original_mounts := {}
var selected_vehicle := "kaveri"
var walker := preload("res://m8_walk.gd").new()
var passengers := preload("res://m8_passengers.gd").new()
var foot_camera := Camera3D.new()
var walk_hud := Label.new()
var walk_notice := ""
var walk_notice_time := 0.0
var walk_fuel_selected := false
var weather := preload("res://weather.gd").new()
var weather_sky := preload("res://weather_sky.gd").new()
var precipitation := preload("res://precipitation.gd").new()
var weather_audio := preload("res://weather_audio.gd").new()
var _weather_exposure := 1.0
var _sky_elapsed := 0.0
var _weather_label := ""
var _ai_weather_factor := 1.0
var traffic := Traffic.new()
var traffic_view := preload("res://traffic_view.gd").new()
var road_signs := preload("res://road_signs.gd").new()
var enforcement := preload("res://enforcement.gd").new()
var merge_watch := preload("res://merge_watch.gd").new()
var limit_state: Dictionary = {}
var road_hud := PanelContainer.new()
var road_hud_text := Label.new()
var _road_direction := 1
var sim := Motion.new()
var wheels := {}
var wheel_angles := [0.0,0.0,0.0,0.0]
var brake_lamps := []
var body := Node3D.new()
var camera := Camera3D.new()
var info := Label.new()
const Alps = preload("res://alps.gd")
var terrain := preload("res://stream.gd").new()
var nav := preload("res://navigator.gd").new()
var cockpit := false
var bonnet := false
var kit := preload("res://equipment.gd").new()
var cluster := preload("res://cluster.gd").new()
var door := Node3D.new()
var glass: MeshInstance3D
var m91_exterior: Node3D
var m91_cockpit: Node3D
var m91_door_skin: Node3D
var m91_door_pane: Node3D
var braking := 0.0
var pad := -1
var rig := preload("res://m12_rig.gd").new()
var rig_setup := preload("res://m12_calibration.gd").new()
var rig_button := Button.new()
var rig_feedback: Variant
var rig_armed := false
var rig_focused := true
var action_keys := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_H,KEY_Q,KEY_E]
var defaults := action_keys.duplicate()
var mode_id := "free_roam"
var objectives := Modes.new()
var career := Career.new()
var school := School.new()
var mode_hud := Label.new()
var trip_choice := 0
var pending_purchase := ""
var _free_fines := true
var garage_save_clock := 0.0
var _free_garage := {}
var _free_odometer := 0.0
const REGION_IDS := ["val_sera","lago_bruma","col_vetro"]
var _region_owned := "val_sera"
var _val_traffic := 1
var remap := -1
var ticks := 0
var menu := preload("res://menu.gd").new()
var hud := PanelContainer.new()
var wheel := MeshInstance3D.new()
var driving := false
var android_touch: Control
var android_sound: Node
var android_sun: DirectionalLight3D
var android_environment: Environment
var android_atmosphere: Node3D
var android_quality := 1
const ANDROID_SIZES := [Vector2i(800,360),Vector2i(1040,468),Vector2i(1280,576)]
var android_drive := OS.has_feature("android") or OS.get_cmdline_user_args().has("--android-m1") or OS.get_cmdline_user_args().has("--android-m3") or OS.get_cmdline_user_args().has("--android-m4")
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

func place(s: float,branch := false) -> void:
	sim.position = Alps.point(s,Alps.spur(s) if branch else 0.0)
	sim.position.y = 0
	sim.yaw = Alps.heading(s,branch)
	terrain.load_at(s,1,true)
	body.position = sim.position+Vector3.UP*Alps.altitude(s)
	body.rotation = Vector3(Alps.slope(sim.position,sim.yaw),sim.yaw,0)
	body.reset_physics_interpolation()
	# Recovery/capture repositioning is not a travelled road segment.
	if traffic_view.is_inside_tree():
		enforcement.reset_transient()
		merge_watch.reset()
		_road_direction = 1
		set_traffic_density(traffic.density)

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
	door.position = M91_DOOR_PIVOT
	shape(door,BoxMesh.new(),"cb4c26",Vector3(0,0.605,0.65),Vector3(0.09,0.59,1.30))
	shape(door,BoxMesh.new(),"1e282c",Vector3(0.056,0.79,1.09),Vector3(0.025,0.036,0.21))
	shape(door,BoxMesh.new(),"1a303b",M91_GLASS_REST,Vector3(0.025,0.53,1.3))
	glass = door.get_child(-1) as MeshInstance3D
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
			shape(body,tyre,"191d20",Vector3(side*0.73,0.32,z),Vector3.ONE)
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
	body.get_child(-1).name = "LegacyFloor"
	_hide_legacy_coachwork()
	M91Finish.fit_optics(kit)
	camera.far = 420
	set_view()

func _hide_legacy_coachwork() -> void:
	# Collision/seat/camera hardpoints are independent of these display meshes.
	# Keep the live brake materials, plate, floor and wheel/door/glass pivots.
	for child in body.get_children():
		if not (child is MeshInstance3D) or child == wheel or wheels.values().has(child):
			continue
		var mesh := child as MeshInstance3D
		if mesh.mesh is PrimitiveMesh and mesh.mesh.material in brake_lamps:
			continue
		if mesh.position.is_equal_approx(Vector3(0,0.55,0.85)) or mesh.position.is_equal_approx(Vector3(0,0.04,-1)):
			continue
		mesh.hide()
	for node in door.get_children():
		if node is MeshInstance3D and node != glass:
			node.hide()
	for mount in wheels.values():
		for trim in mount.get_children():
			if trim is MeshInstance3D:
				trim.hide()

func _replace_m91_coachwork(id: String) -> void:
	for old in [m91_exterior, m91_cockpit, m91_door_skin, m91_door_pane]:
		if is_instance_valid(old):
			old.get_parent().remove_child(old)
			old.free()
	m91_door_skin = null
	m91_door_pane = null
	glass.scale = Vector3.ONE
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id in ["nilgiri", "satpura"]:
		m91_exterior = M91SUVs.build(id)
		m91_door_skin = m91_exterior.get_node("DoorSkin")
		m91_door_pane = m91_exterior.get_node("DoorPane")
		m91_exterior.remove_child(m91_door_skin)
		m91_exterior.remove_child(m91_door_pane)
		m91_door_skin.position -= M91_DOOR_PIVOT
		m91_door_pane.position -= M91_DOOR_PIVOT + M91_GLASS_REST
		glass.mesh = null
		m91_door_pane.name = "M91DoorPane"
		glass.add_child(m91_door_pane)
	else:
		m91_exterior = M91Hatches.build(id)
		m91_door_skin = M91Hatches.build_door(id)
		glass.mesh = M91Hatches.window_mesh(id)
	m91_exterior.name = "M91Exterior"
	body.add_child(m91_exterior)
	m91_door_skin.name = "M91DoorSkin"
	door.add_child(m91_door_skin)
	m91_cockpit = M91Cockpit.build(id)
	m91_cockpit.name = "M91Cockpit"
	body.add_child(m91_cockpit)
	M91Cockpit.update_instruments(m91_cockpit,sim.speed,sim.rpm,float(vehicle_profile.redline))

func _m91_wheel_pose(index: int) -> Basis:
	# Cancel only the coachwork scale, not the mount position. The physical
	# radius/width are built into the tyre mesh, so taller bodies don't oval it.
	return Basis.from_scale(Vector3.ONE / body.scale) * Basis(Vector3.UP,sim.steer[index]) * Basis(Vector3.RIGHT,wheel_angles[index]) * Basis(Vector3.FORWARD,-PI/2)

func _vehicle_note(value: String) -> void:
	service_notice = value
	service_timer = 4.0

func _configure_vehicle_systems(profile: Dictionary) -> void:
	mechanical.battery_capacity_ah = profile.battery_ah
	mechanical.redline_rpm = profile.redline
	tyres.cold_pressure_kpa = profile.tyre_kpa
	tyres.impact_factor = profile.damage_factor
	ford.vehicle_mass = profile.mass
	ford.intake_height = profile.intake_m
	nav.tank_capacity = profile.fuel_l

func _apply_vehicle_identity(id: String) -> void:
	var reference := Fleet.profile("kaveri")
	var sx := float(vehicle_profile.width) / float(reference.width)
	var sy := float(vehicle_profile.body_height) / float(reference.body_height)
	var sz := float(vehicle_profile.wheelbase) / float(reference.wheelbase)
	body.scale = Vector3(sx,sy,sz)
	for i in 4:
		var mount: MeshInstance3D = wheels[i]
		mount.position = original_mounts[i]
		if id != "kaveri":
			mount.position.x = signf(float(original_mounts[i].x))*float(vehicle_profile.track)*0.5/sx
		mount.position.y = (0.32 + float(vehicle_profile.radius) - 0.30 + sim.compression[i])/sy
		mount.mesh = M91Wheels.mesh_for(id,float(vehicle_profile.radius),M91Wheels.width_for(id),-1 if i % 2 == 0 else 1)
		mount.material_override = null
		mount.basis = _m91_wheel_pose(i)
	_replace_m91_coachwork(id)
	if android_m4_enabled():
		# Kaveri already has a modeled undertray; the flat legacy slab duplicates it.
		body.get_node("LegacyFloor").visible = id != "kaveri"
		if id == "kaveri":
			preload("res://android_m3_car.gd").install(self)
		preload("res://android_m4_car.gd").install(self)
	kit.motor.stop()
	kit.motor.stream = Tones.for_profile(id,stock_motor)
	menu.vehicle_caption.text = "%s    /    %s    /    Keep right" % [vehicle_profile.display_name,Alps.region_title()]
	menu.vehicle_select.select(Fleet.IDS.find(id))
	set_view()

func select_vehicle(id: String) -> bool:
	if id not in Fleet.IDS or (mode_id == "career" and not career.can_drive(id)):
		return false
	if id == selected_vehicle:
		return true
	if driving or walker.on_foot or passengers.seated_count() > 0 or sim.running or kit.crank > 0.0 or absf(sim.speed) > 0.15 or absf(sim.lateral) > 0.15 or absf(sim.yaw_rate) > 0.10 or ford.water_depth > 0.02 or ford.flooded:
		menu.vehicle_select.select(Fleet.IDS.find(selected_vehicle))
		menu.vehicle_caption.text = "Stop, switch off the engine and leave any passenger before swapping."
		return false
	if sim.record:
		sim.toggle_log()
	_store_current_garage()
	vehicle_states[selected_vehicle] = [mechanical,tyres,ford,nav.fuel,sim.four_wheel]
	var new_profile := Fleet.profile(id)
	var next := Motion.new()
	if not next.configure_vehicle(id):
		return false
	next.position = sim.position
	next.yaw = sim.yaw
	next.running = false
	next.engine = 0.0
	next.assist = sim.assist
	if not next.assist:
		next.gear = 0
	var previous: Array = vehicle_states.get(id,[])
	if previous.is_empty():
		mechanical = preload("res://m7_powertrain.gd").new()
		tyres = preload("res://m7_tyres.gd").new()
		ford = Ford.new()
		nav.fuel = float(new_profile.fuel_l)*0.60
	else:
		mechanical = previous[0]
		tyres = previous[1]
		ford = previous[2]
		nav.fuel = previous[3]
		if bool(previous[4]):
			next.set_four_wheel(true)
	sim = next
	cluster.sim = sim
	selected_vehicle = id
	vehicle_profile = new_profile
	_configure_vehicle_systems(vehicle_profile)
	if previous.is_empty():
		tyres.repair()
	if mode_id == "career":
		career.restore_vehicle(id,mechanical,tyres,ford,nav,kit)
	service_progress = 0.0
	kit.door_open = false
	_apply_vehicle_identity(id)
	body.reset_physics_interpolation()
	return true

func set_view() -> void:
	camera.position = Vector3(0.34,1.21+kit.seat,-1.51) if cockpit else (Vector3(0,1.08,-2.3) if bonnet else Vector3(0,3.1,6.3))
	camera.rotation = Vector3(-0.06 if cockpit or bonnet else -0.23,0,0)
	camera.fov = 68 if cockpit else 56
	# M4 only: frame the car against the vanishing point instead of looking
	# down on its roof. Do not change the driver's seat, bonnet, or desktop.
	if not cockpit and not bonnet and (OS.has_feature("android") or OS.get_cmdline_user_args().has("--android-m4")):
		camera.position = Vector3(0,2.12,4.85)
		camera.rotation.x = -0.145
		camera.fov = 57.0
	if accessible.steady: accessible.update_view()

func _mechanical_start() -> bool:
	if ford.flooded or _ford_depth_at(sim.position) >= ford.intake_height:
		service_notice = "Water in intake / Leave ford or recover"
		service_timer = 3.0
		return false
	if nav.fuel <= 0.0 or not mechanical.consume_start():
		service_notice = "Out of fuel" if nav.fuel <= 0.0 else "Battery too low / Service at a petrol station"
		service_timer = 3.0
		return false
	return true

func _service_tick(dt: float, held: bool) -> void:
	service_timer = maxf(0.0,service_timer-dt)
	if not held or not nav.near_pump or sim.running or kit.crank > 0.0 or absf(sim.speed) > 0.15:
		service_progress = 0.0
		return
	if service_progress < SERVICE_SECONDS:
		service_progress += dt
		if service_progress >= SERVICE_SECONDS:
			if mode_id == "career" and not career.pay_service():
				service_notice = "Service payment unavailable"
				service_timer = 3.0
				return
			mechanical.service()
			tyres.repair()
			ford.recover()
			service_notice = "Serviced / Battery, wear and tyres"
			service_timer = 3.0

func _ford_depth_at(point: Vector3) -> float:
	if _is_expansion():
		return 0.0
	var station := Alps.station(point)
	return Ford.depth_at(station,Alps.offset_at(point,station))

func _walk_blocked(point: Vector3) -> bool:
	if _ford_depth_at(point) > 0.24:
		return true
	for vehicle in traffic.cars:
		var location := traffic.world_position(vehicle)
		if Vector2(point.x-location.x,point.z-location.z).length_squared() < 2.45*2.45:
			return true
	return false

func _walk_view() -> void:
	foot_camera.position = walker.eye_position()
	foot_camera.rotation = Vector3(walker.pitch,walker.yaw,0.0)

func _toggle_walk() -> void:
	walk_fuel_selected = false
	if walker.on_foot:
		if walker.try_enter(sim,terrain.active,_walk_blocked):
			kit.door_open = false
			camera.make_current()
			set_view()
			if DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		var fallback:=rig.fallback_pad()
		var parking := Input.is_key_pressed(action_keys[5]) or _android_held("hand") or (fallback>=0 and Input.is_joy_button_pressed(fallback,JOY_BUTTON_RIGHT_STICK))
		if walker.try_exit(sim,terrain.active,parking,_walk_blocked):
			_stop_rig_feedback()
			rig.reset_latches()
			kit.door_open = true
			_walk_view()
			foot_camera.make_current()
			if not OS.has_feature("android") and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	walk_notice = walker.message
	walk_notice_time = 3.0

func _is_expansion() -> bool:
	return Alps.region_id != "val_sera"

func select_region(id: String) -> bool:
	if id == Alps.region_id:
		return true
	if id != "val_sera" and mode_id != "free_roam":
		menu.region_select.select(REGION_IDS.find(Alps.region_id))
		menu.mode_hint.show()
		menu.mode_hint.text = "Select Free Roam to explore another region; courses use Val Sera."
		return false
	if id not in REGION_IDS or driving or walker.on_foot or passengers.seated_count() > 0 or sim.running or kit.crank > 0.0 or absf(sim.speed) > 0.15 or ford.flooded:
		menu.region_select.select(REGION_IDS.find(Alps.region_id))
		menu.vehicle_caption.text = "Park with the engine off and no rider before changing region."
		return false
	if not _is_expansion():
		_val_traffic = traffic.density
	# A worker samples global route geometry. Finish its old snapshot before
	# changing the route, then load a fresh skirt before exposing the camera.
	terrain.reset_region()
	if not Alps.set_region(id):
		return false
	_region_owned = id
	road_signs.visible = not _is_expansion()
	passengers.visible = not _is_expansion()
	menu.traffic_density.disabled = _is_expansion()
	menu.enforcement_switch.disabled = _is_expansion() or mode_id in ["career","driving_school"]
	place(0.0)
	set_traffic_density(0 if _is_expansion() else _val_traffic)
	nav.refresh_region()
	nav.queue_redraw()
	menu.region_select.select(REGION_IDS.find(id))
	menu.vehicle_caption.text = "%s    /    %s    /    Keep right" % [vehicle_profile.display_name,Alps.region_title()]
	return true

func _on_foot_at_pump() -> bool:
	if not walker.on_foot or sim.running or kit.crank > 0.0 or absf(sim.speed) > 0.10:
		return false
	return nav.on_foot_pump(walker.position,sim.position)

func _interact_on_foot() -> void:
	walk_fuel_selected = false
	walk_notice = "" if _is_expansion() else passengers.interact(true,walker.position,sim.position,sim.speed)
	if walk_notice.is_empty():
		if _on_foot_at_pump():
			walk_fuel_selected = true
			walk_notice = "Fuel pump / Keep holding F to refuel the parked car."
		else:
			walk_notice = "No nearby interaction. Look for a passenger or petrol stop."
	walk_notice_time = 4.0

func _stop_rig_feedback() -> void:
	if rig_feedback != null and rig_armed:
		rig_feedback.stop()
	rig_armed=false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		rig_focused=false
		_stop_rig_feedback()
		rig.reset_latches()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		rig_focused=true

func _devices_changed(_device: int, _connected: bool) -> void:
	_stop_rig_feedback()
	rig.discover()
	rig_setup.refresh_devices()

func _open_rig() -> void:
	if driving: return
	_stop_rig_feedback()
	rig.discover()
	menu.hide()
	rig_setup.open(rig)

func _arm_rig() -> void:
	if rig_armed:
		_stop_rig_feedback()
		_vehicle_note("Steering feedback off")
		return
	if not rig_focused or walker.on_foot or rig.steering_device()<0 or rig_feedback==null:
		_vehicle_note("Feedback unavailable: calibrate a supported wheel in Driver setup first.")
		return
	rig_armed=rig_feedback.arm(rig.steering_device(),0.25)
	_vehicle_note(str(rig_feedback.status))

func _exit_tree() -> void:
	_stop_rig_feedback()
	if _region_owned != "val_sera" and Alps.region_id == _region_owned:
		# Child stream exit has already joined its workers.
		Alps.set_region("val_sera")

func _ready() -> void:
	kit.start_allowed = _mechanical_start
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var driving_sky := Sky.new()
	if android_m4_enabled():
		driving_sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = driving_sky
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
	env.fog_density = 0.00235
	env.fog_light_color = Color("bed3df")
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47,-38,0)
	add_child(sun)
	if android_drive:
		android_sun = sun
		android_environment = env
	weather_sky.bind(env,sun)
	add_child(precipitation)
	add_child(weather_audio)
	add_child(terrain)
	# A visual ford strip on the optional gravel spur; no collider or road changes.
	var water := MeshInstance3D.new()
	var strip := PlaneMesh.new()
	strip.size = Vector2(8.6,Ford.FORD_HALF_LENGTH*1.86)
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color("446b78")
	water_material.roughness = 0.48
	strip.material = water_material
	water.mesh = strip
	water.position = Alps.point(Ford.FORD_STATION,Alps.spur(Ford.FORD_STATION),0.035)
	water.rotation.y = Alps.heading(Ford.FORD_STATION,true)
	add_child(water)
	add_child(status_mechanical)
	status_mechanical.position = Vector2(14,104)
	status_mechanical.add_theme_font_size_override("font_size",13)
	status_mechanical.add_theme_constant_override("outline_size",6)
	status_mechanical.modulate = Color("fcefca")
	if android_m3_enabled():
		preload("res://android_m3_world.gd").attach(terrain)
	if android_m4_enabled():
		preload("res://android_m4_world.gd").attach(terrain)
	terrain.load_at(0,1,true)
	build_car()
	foot_camera.fov = 68.0
	add_child(foot_camera)
	add_child(passengers)
	passengers.attach_vehicle(body)
	add_child(walk_hud)
	walk_hud.position = Vector2(16,16)
	walk_hud.add_theme_font_size_override("font_size",16)
	walk_hud.add_theme_color_override("font_color",Color("fff4df"))
	walk_hud.add_theme_constant_override("outline_size",7)
	walk_hud.hide()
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
	nav.scene = self
	add_child(nav)
	add_child(menu)
	rig.restore()
	rig.discover()
	Input.joy_connection_changed.connect(_devices_changed)
	rig_button.text="Driver setup"
	rig_button.tooltip_text="Profiles, steering, pedals, H-pattern calibration and mouse steering"
	menu.weather_effects.get_parent().add_child(rig_button)
	rig_button.pressed.connect(_open_rig)
	# Insert into the menu's explicit forward and backward keyboard focus cycle.
	menu.weather_effects.focus_next=menu.weather_effects.get_path_to(rig_button)
	rig_button.focus_previous=rig_button.get_path_to(menu.weather_effects)
	rig_button.focus_next=rig_button.get_path_to(menu.access_options)
	menu.access_options.focus_previous=menu.access_options.get_path_to(rig_button)
	var setup_layer:=CanvasLayer.new()
	setup_layer.layer=5
	add_child(setup_layer)
	setup_layer.add_child(rig_setup)
	rig_setup.closed.connect(func(): menu.show(); rig_button.grab_focus())
	var ffb_path:="res://m12_feedback.gd"
	if ResourceLoader.exists(ffb_path):
		rig_feedback=load(ffb_path).new()
	for i in 4:
		original_mounts[i] = wheels[i].position
	stock_motor = kit.motor.stream
	_configure_vehicle_systems(vehicle_profile)
	_apply_vehicle_identity(selected_vehicle)
	menu.vehicle_select.item_selected.connect(func(index: int):
		if index >= 0 and index < Fleet.IDS.size():
			_choose_owned_vehicle(Fleet.IDS[index])
	)
	if not smoke and not capture:
		sim.running = false
		sim.engine = 0
	var config := ConfigFile.new()
	if config.load("user://controls.cfg")==OK:
		action_keys = config.get_value("keyboard","keys",defaults)
	_configure_weather_menu()
	menu.drive.connect(start)
	menu.region_select.item_selected.connect(func(index: int): select_region(REGION_IDS[index]))
	add_child(traffic_view)
	add_child(road_signs)
	road_signs.configure(Junctions.sign_anchors(), SpeedLimits.sign_posts())
	road_signs.update_signals(Junctions.signal_phase(traffic.clock, false), Junctions.signal_phase(traffic.clock, true))
	_build_road_hud()
	var traffic_config := ConfigFile.new()
	var tier := 1 # Light by default on the target integrated GPU.
	if traffic_config.load("user://traffic.cfg") == OK:
		var saved: Variant = traffic_config.get_value("traffic", "density", 1)
		if saved is int:
			tier = clampi(saved, 0, 3)
		var fines: Variant = traffic_config.get_value("traffic", "fines", true)
		if fines is bool:
			enforcement.enabled = fines
	_free_fines = enforcement.enabled
	menu.enforcement_switch.set_pressed_no_signal(enforcement.enabled)
	set_traffic_density(tier)
	menu.density_changed.connect(func(level: int):
		set_traffic_density(level)
		_save_road_settings()
	)
	menu.enforcement_switch.toggled.connect(func(enabled: bool):
		_free_fines = enabled
		enforcement.enabled = enabled
		merge_watch.reset()
		_refresh_road_hud()
		_save_road_settings()
	)
	career.load_profile(CREDIT_FILE)
	trip_store.open()
	if smoke and OS.get_cmdline_user_args().has("--m14-check-profile"):
		# Explicit CI opt-in: check the production loader, not just file survival.
		print("GHATLINE_M14_LOADED generation=%d jobs=%d" % [career.generation, career.jobs])
	passengers.boarded.connect(func(id: String, stop: String): career.boarded(id,stop))
	passengers.alighted.connect(func(id: String, stop: String): career.alighted(id,stop))
	menu.mode_select.item_selected.connect(_preview_mode)
	menu.trip_select.item_selected.connect(func(_id: int): menu.launch.text = "Start selected trip     →")
	menu.buy_vehicle.pressed.connect(_buy_pending_vehicle)
	mode_hud.add_theme_font_size_override("font_size",13)
	mode_hud.add_theme_constant_override("outline_size",7)
	mode_hud.modulate = Color("fff4df")
	mode_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode_hud.hide()
	add_child(mode_hud)
	add_child(accessible)
	accessible.bind(self,menu.access_options)
	_preview_mode(0)
	hud.hide()
	if android_drive:
		_setup_android_drive()
	if smoke:
		start()

func _setup_android_drive() -> void:
	# Keep this single-route test independent of the desktop menu and renderer.
	menu.hide()
	set_traffic_density(0)
	enforcement.enabled = false
	precipitation.set_enabled(false)
	weather.set_preset("Clear",true)
	weather.set_hour(16.5 if android_m3_enabled() else 15.0)
	weather.set_day_length(0.0)
	_refresh_climate()
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	android_touch = preload("res://android_touch.gd").new()
	android_touch.road = self
	layer.add_child(android_touch)
	if android_m4_enabled():
		var guide := preload("res://android_m4_navigation.gd").new()
		guide.name = "MobileNavigation"
		guide.setup(self,android_touch)
		android_touch.add_child(guide)
	if android_m3_enabled():
		android_atmosphere = preload("res://android_m4_atmosphere.gd").new() if android_m4_enabled() else preload("res://android_m3_atmosphere.gd").new()
		add_child(android_atmosphere)
		android_atmosphere.bind(android_environment, body)
		preload("res://android_m3_car.gd").install(self)
		if OS.has_feature("android") or OS.get_cmdline_user_args().has("--android-m4"):
			preload("res://android_m4_car.gd").install(self)
		kit.mobile_lamp_emission = true
	if not OS.get_cmdline_user_args().has("--android-legacy-m1"):
		kit.use_stock_motor = false
		android_sound = preload("res://android_sound.gd").new()
		add_child(android_sound)
		apply_android_graphics(android_touch.quality)
	if android_m4_enabled():
		preload("res://android_m4_world_options.gd").restore(self)
	if OS.has_feature("android"):
		Engine.max_fps = 30

func android_m3_enabled() -> bool:
	return OS.get_cmdline_user_args().has("--android-m3") or android_m4_enabled()

func android_m4_enabled() -> bool:
	return OS.has_feature("android") or OS.get_cmdline_user_args().has("--android-m4")

func apply_android_graphics(choice: int) -> void:
	if not android_drive or android_sun == null:
		return
	android_quality = clampi(choice, 0, ANDROID_SIZES.size()-1)
	if android_m4_enabled():
		precipitation.budget = preload("res://android_m4_world_options.gd").particle_budget(android_quality)
	get_window().content_scale_size = ANDROID_SIZES[android_quality]
	# The full logical viewport scales independent of the control layout.
	if android_atmosphere != null:
		android_atmosphere.set_tier(android_quality)
	get_viewport().msaa_3d = Viewport.MSAA_2X if android_quality == 2 else Viewport.MSAA_DISABLED
	android_sun.shadow_enabled = android_quality > 0
	android_sun.directional_shadow_max_distance = 44.0 if android_quality == 1 else 72.0
	android_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	android_sun.shadow_bias = 0.32 if android_m4_enabled() else 0.12
	android_sun.shadow_normal_bias = 1.65 if android_m4_enabled() else 1.0
	camera.far = 320.0 if android_quality == 0 else (420.0 if android_quality == 1 else 530.0)

func _weather_index(settings: ConfigFile, key: String, last: int, fallback: int) -> int:
	var v: Variant = settings.get_value("weather", key, fallback)
	return int(v) if v is int and v >= 0 and v <= last else fallback

func _configure_weather_menu() -> void:
	var settings := ConfigFile.new()
	settings.load("user://weather.cfg")
	menu.weather_preset.select(_weather_index(settings,"preset",menu.PRESETS.size()-1,0))
	menu.time_of_day.select(_weather_index(settings,"hour",menu.START_HOURS.size()-1,1))
	menu.day_length.select(_weather_index(settings,"day_length",menu.DAY_SECONDS.size()-1,0))
	var effects: Variant = settings.get_value("weather","effects",true)
	menu.weather_effects.set_pressed_no_signal(effects if effects is bool else true)
	weather.set_preset(menu.PRESETS[menu.weather_preset.selected],true)
	weather.set_hour(menu.START_HOURS[menu.time_of_day.selected])
	weather.set_day_length(menu.DAY_SECONDS[menu.day_length.selected])
	precipitation.set_enabled(menu.weather_effects.button_pressed)
	_refresh_climate()
	menu.weather_preset.item_selected.connect(func(index: int):
		weather.set_preset(menu.PRESETS[index],true)
		_refresh_climate()
		_save_climate()
	)
	menu.time_of_day.item_selected.connect(func(index: int):
		weather.set_hour(menu.START_HOURS[index])
		_refresh_climate()
		_save_climate()
	)
	menu.day_length.item_selected.connect(func(index: int):
		weather.set_day_length(menu.DAY_SECONDS[index])
		_save_climate()
	)
	menu.weather_effects.toggled.connect(func(enabled: bool):
		precipitation.set_enabled(enabled)
		_save_climate()
	)

func _save_climate() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("weather","preset",menu.weather_preset.selected)
	cfg.set_value("weather","hour",menu.time_of_day.selected)
	cfg.set_value("weather","day_length",menu.day_length.selected)
	cfg.set_value("weather","effects",menu.weather_effects.button_pressed)
	cfg.save("user://weather.cfg")

func _refresh_climate() -> void:
	weather_sky.apply(weather.snapshot())
	if android_atmosphere != null and android_atmosphere.has_method("apply_weather"):
		android_atmosphere.apply_weather(weather.snapshot(), android_sun)
	terrain.ground_material.set_shader_parameter("scenic_wetness",weather.wetness)
	terrain.ground_material.set_shader_parameter("scenic_snow",weather.snow_cover)
	terrain.ground_material.set_shader_parameter("scenic_wind",weather.wind)
	_weather_label = "%s    •    %d m visibility" % [weather.status_text(),roundi(weather.visibility_m)]
	# Lower target speeds independently from the posted limits used to issue fines.
	_ai_weather_factor = clampf(minf(lerpf(0.44, 1.0, smoothstep(30.0,230.0,weather.visibility_m)),
		1.0-0.12*weather.wetness-0.24*weather.snow_cover), 0.40, 1.0)

func _traffic_safe_limit(station: float, direction: int = 1) -> float:
	return float(SpeedLimits.speed_limit(station,direction)) * _ai_weather_factor

func _pause_weather() -> void:
	weather_audio.silence()
	precipitation.update_weather(0.0,camera,weather.rain,weather.snow,false)

func _save_road_settings() -> void:
	var settings := ConfigFile.new()
	settings.set_value("traffic", "density", traffic.density)
	settings.set_value("traffic", "fines", _free_fines)
	settings.save("user://traffic.cfg")

func _build_road_hud() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("10231fee")
	style.border_width_left = 3
	style.border_color = Color("bbec96")
	style.set_content_margin_all(7)
	road_hud.add_theme_stylebox_override("panel", style)
	road_hud_text.add_theme_font_size_override("font_size", 13)
	road_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road_hud_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road_hud.add_child(road_hud_text)
	add_child(road_hud)
	road_hud.hide()

func set_traffic_density(level: int) -> void:
	var s := Alps.station(sim.position)
	traffic.configure(0 if _is_expansion() else clampi(level, 0, 3), s)
	menu.traffic_density.select(traffic.density)
	traffic_view.sync(traffic, s)
	limit_state = SpeedLimits.hud_state(s, sim.speed * 3.6, _road_direction)
	_refresh_road_hud()

func _refresh_road_hud() -> void:
	if _is_expansion():
		road_hud_text.text = Alps.region_title() + "   •   Free exploration\n" + _weather_label
		road_hud_text.modulate = Color("dcebe0")
		return
	var value := "%s    •    %s" % [limit_state.text, "FINES %d cr" % enforcement.total_fines if enforcement.enabled else "FINES OFF"]
	value += "\n" + _weather_label
	if not enforcement.feedback.is_empty():
		value += "\n" + enforcement.feedback
	road_hud_text.text = value
	road_hud_text.modulate = Color("ffcb82") if limit_state.over or not enforcement.feedback.is_empty() else Color("dcebe0")

func _step_roads(dt: float, previous: Vector3, station: float) -> void:
	if _is_expansion():
		_refresh_road_hud()
		return
	var ds := wrapf(station - Alps.station(previous), -Alps.LENGTH * 0.5, Alps.LENGTH * 0.5)
	if absf(ds) > 0.0001:
		_road_direction = 1 if ds > 0.0 else -1
	traffic.tick(dt, sim.position, _traffic_safe_limit, Junctions.traffic_control_limit)
	traffic_view.sync(traffic, station)
	var now := float(traffic.clock)
	road_signs.update_signals(Junctions.signal_phase(now, false), Junctions.signal_phase(now, true))
	var speed_kmh := sim.speed * 3.6
	limit_state = SpeedLimits.hud_state(station, speed_kmh, _road_direction)
	var approaches := merge_watch.at_merge(previous, sim.position, Junctions.player_approaches(previous, sim.position))
	var conflicts := {}
	for line in approaches:
		if line.kind == "yield" and line.crossed:
			# At the upper join the right-hand branch feeds only the ascending
			# lane. At the lower join the branch crosses that lane to join the other.
			conflicts[line.id] = traffic.has_conflict(line.conflict_station, 3.0, 1 if line.direction > 0 else 0)
	enforcement.step(dt, speed_kmh, limit_state.limit, approaches, now, Junctions.signal_phase, conflicts)
	_refresh_road_hud()

func _preview_mode(index: int) -> void:
	var candidate: String = GAME_MODES[index]
	menu.trip_select.disabled = candidate != "road_trip"
	menu.buy_vehicle.hide()
	pending_purchase = ""
	menu.mode_hint.visible = candidate != "free_roam"
	menu.mode_hint.text = {
		"road_trip":"Follow the route checkpoints in order; your progress saves offline.",
		"off_road":"Take the signed gravel route and cross the ford without flooding.",
		"career":"Complete paid jobs or rides. Budget for fuel, service and fines.",
		"driving_school":"Practise a controlled start, braking, turning and stopping.",
	}.get(candidate,"")
	menu.launch.text = "Start drive     →" if candidate != mode_id else menu.launch.text

func _choose_owned_vehicle(id: String) -> void:
	if (mode_id == "career" or menu.mode_select.selected == 3) and not career.can_drive(id):
		pending_purchase = id
		menu.buy_vehicle.text = "Buy %s • %d cr" % [Fleet.profile(id).display_name,career.price(id)]
		menu.buy_vehicle.show()
		menu.vehicle_select.select(Fleet.IDS.find(selected_vehicle))
		return
	pending_purchase = ""
	menu.buy_vehicle.hide()
	select_vehicle(id)

func _buy_pending_vehicle() -> void:
	if pending_purchase.is_empty() or menu.mode_select.selected != 3 or driving or walker.on_foot or passengers.seated_count() > 0 or sim.running or absf(sim.speed)>0.15:
		return
	var requested := pending_purchase
	if career.purchase_vehicle(requested):
		menu.mode_hint.text = "%s purchased" % Fleet.profile(requested).display_name
		pending_purchase = ""
		menu.buy_vehicle.hide()
		select_vehicle(requested)
	else:
		menu.mode_hint.text = "Not enough credits. Finish a job or a passenger trip."

func _store_current_garage() -> void:
	if mode_id == "career":
		career.park_vehicle(selected_vehicle,mechanical,tyres,ford,nav.fuel,kit.odometer)
		career.save_now()

func _save_mode() -> void:
	_store_current_garage()
	if mode_id in ["road_trip","off_road"]:
		trip_store.write(objectives.snapshot())

func _activate_mode(candidate: String, itinerary: int) -> void:
	_save_mode()
	var leaving_career := mode_id == "career" and candidate != "career"
	if candidate == "career" and mode_id != "career":
		vehicle_states[selected_vehicle] = [mechanical,tyres,ford,nav.fuel,sim.four_wheel]
		_free_garage = vehicle_states
		_free_odometer = kit.odometer
		vehicle_states = {}
		mechanical = preload("res://m7_powertrain.gd").new()
		tyres = preload("res://m7_tyres.gd").new()
		ford = Ford.new()
		_configure_vehicle_systems(vehicle_profile)
	mode_id = candidate
	trip_choice = itinerary if candidate == "road_trip" else 0
	career.set_active(candidate == "career",enforcement.total_fines)
	enforcement.enabled = _free_fines or candidate in ["career","driving_school"]
	menu.enforcement_switch.disabled = candidate in ["career","driving_school"]
	menu.enforcement_switch.set_pressed_no_signal(enforcement.enabled)
	enforcement.reset_transient()
	if leaving_career:
		vehicle_states = _free_garage
		var saved: Array = vehicle_states.get(selected_vehicle,[])
		if saved.is_empty():
			mechanical = preload("res://m7_powertrain.gd").new()
			tyres = preload("res://m7_tyres.gd").new()
			ford = Ford.new()
			nav.fuel = float(vehicle_profile.fuel_l)*0.60
			sim.set_four_wheel(false)
		else:
			mechanical = saved[0]
			tyres = saved[1]
			ford = saved[2]
			nav.fuel = saved[3]
			sim.set_four_wheel(bool(saved[4]))
		kit.odometer = _free_odometer
		_configure_vehicle_systems(vehicle_profile)
	if candidate == "driving_school":
		reset()
		place(0.0)
		sim.running = false
		sim.engine = 0
		school.start()
	elif candidate in ["road_trip","off_road"]:
		objectives.start(candidate,trip_choice)
		var resume := objectives.suggested_start()
		var saved := trip_store.checkpoint(candidate,trip_choice)
		if not saved.is_empty() and objectives.restore(saved):
			resume = objectives.resume_station()
		reset()
		sim.running = false
		sim.engine = 0
		place(resume)
	elif candidate == "career":
		if not career.can_drive(selected_vehicle):
			# A non-owned free-roam car does not enter the career garage.
			select_vehicle("kaveri")
		career.restore_vehicle(selected_vehicle,mechanical,tyres,ford,nav,kit)
		garage_save_clock = 0.0

func start() -> void:
	if rig_setup.visible: return
	rig.reset_latches()
	var candidate: String = GAME_MODES[maxi(0,menu.mode_select.selected)]
	var itinerary := maxi(0,menu.trip_select.selected)
	if candidate != mode_id or (candidate == "road_trip" and itinerary != trip_choice):
		if walker.on_foot or passengers.seated_count() > 0 or absf(sim.speed)>0.15 or kit.crank > 0.0 or sim.running or ford.flooded or ford.water_depth > 0.02:
			menu.mode_hint.show()
			menu.mode_hint.text = "Park with engine off and no passenger before switching modes."
			return
		if candidate != "free_roam" and _is_expansion() and not select_region("val_sera"):
			return
		_activate_mode(candidate,itinerary)
	menu.hide()
	if not android_drive:
		hud.show()
	driving = true
	if walker.on_foot and not OS.has_feature("android") and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if rig_setup.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			rig_setup._close()
			get_viewport().set_input_as_handled()
		# Do not turn a shifter button into a menu click while testing bindings.
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and rig.reserved.has(event.device):
		get_viewport().set_input_as_handled()
		return
	if walker.on_foot and event is InputEventMouseMotion:
		if driving and not OS.has_feature("android"):
			walker.look(-event.relative.x*0.003,-event.relative.y*0.003)
			_walk_view()
		return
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
	if rig_setup.visible: return
	if event.is_pressed() and not event.is_echo():
		if remap>=0:
			if event.keycode==KEY_ESCAPE:
				remap = -1
				action_keys = defaults.duplicate()
			elif event.keycode not in action_keys.slice(0,remap) and (event.keycode in defaults or event.keycode not in [KEY_N,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_F,KEY_P,KEY_T,KEY_Y,KEY_O,KEY_U,KEY_M,KEY_C,KEY_B,KEY_R,KEY_I,KEY_K,KEY_L,KEY_J,KEY_Z,KEY_X,KEY_V,KEY_G,KEY_SPACE,KEY_F2,KEY_F4,KEY_F6,KEY_F9,KEY_PAGEUP,KEY_PAGEDOWN,KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_7]):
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
			_stop_rig_feedback()
			rig.reset_latches()
			driving = false
			walk_fuel_selected = false
			if walker.on_foot and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			hud.hide()
			kit.silence()
			if android_sound != null:
				android_sound.silence()
			_pause_weather()
			cluster.hide()
			_save_mode()
			if not android_drive:
				menu.show()
			menu.launch.text = "Resume drive     →"
			if not android_drive:
				menu.launch.grab_focus()
		else:
			start()
		return
	if not driving:
		return
	if code == KEY_P:
		_toggle_walk()
		return
	if walker.on_foot:
		if code == KEY_F:
			_interact_on_foot()
		return
	kit.command(code,sim)
	if code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		set_view()
	match code:
		KEY_N: nav.mode = (nav.mode+1)%3
		KEY_BRACKETLEFT: nav.cycle_target(-1)
		KEY_BRACKETRIGHT: nav.cycle_target(1)
		KEY_F2:
			nav.mode = 0
			remap = 0
			_pause_weather()
		KEY_M: sim.assist = not sim.assist
		KEY_7:
			if sim.set_four_wheel(not sim.four_wheel):
				_vehicle_note("Satpura 4H / four-wheel drive" if sim.four_wheel else "Satpura 2H / rear-wheel drive")
			else:
				_vehicle_note("4WD mode is only selectable on a stopped Satpura")
		KEY_T:
			if vehicle_profile.drive != "FWD":
				_vehicle_note("The FWD assist is unavailable on Satpura; stop and use 7 to select 4H")
				return
			ford.traction_assist = not ford.traction_assist
			service_notice = "FWD loose-ground assist " + ("ON" if ford.traction_assist else "OFF")
			service_timer = 3.0
		KEY_F9: _arm_rig()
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
		if mode_id == "driving_school":
			place(0.0)
			sim.running = false
			sim.engine = 0
			school.start()
		elif mode_id in ["road_trip","off_road"]:
			objectives.invalidate_travel()
		elif mode_id == "career":
			career.interrupt_trip()


func reset() -> void:
	var s := Alps.station(sim.position)
	var assisted := sim.assist
	var drive_mode := sim.four_wheel
	if sim.record:
		sim.toggle_log()
	sim = Motion.new()
	sim.configure_vehicle(selected_vehicle)
	if drive_mode:
		sim.set_four_wheel(true)
	cluster.sim = sim
	kit.crank = 0
	kit.signal_dir = 0
	kit.door_open = false
	sim.assist = assisted
	if not assisted:
		sim.gear = 0
	place(s)
	ford.recover()
	if nav.fuel<=0:
		sim.running = false
		sim.engine = 0
		var pump := float(Alps.pump_stations()[0])
		place(pump)
		sim.position += Alps.right(pump)*11

func _android_held(action: String) -> bool:
	return android_m4_enabled() and android_touch != null and android_touch._held(action)

func _physics_process(dt: float) -> void:
	if not driving:
		return
	if remap>=0:
		kit.silence()
		return
	pad = rig.fallback_pad()
	var drive := float(Input.is_key_pressed(action_keys[0]))
	var steer := float(Input.is_key_pressed(action_keys[2]))-float(Input.is_key_pressed(action_keys[3]))
	if smoke:
		drive = 1
	ticks += 1
	var brake := float(Input.is_key_pressed(action_keys[1]) or Input.is_key_pressed(KEY_SPACE))
	var clutch := float(Input.is_key_pressed(action_keys[4]) or _android_held("clutch"))
	var hand := Input.is_key_pressed(action_keys[5]) or _android_held("hand")
	var keyboard:=rig.smooth_keys(drive,brake,dt)
	drive=keyboard.x
	brake=keyboard.y
	if rig.current().mouse and not walker.on_foot and steer==0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var rect:=get_viewport().get_visible_rect()
		var x:=clampf((get_viewport().get_mouse_position().x-rect.position.x)/maxf(1,rect.size.x)*2.0-1.0,-1,1)
		steer=-signf(x)*clampf((absf(x)-0.04)/0.96,0,1)

	if pad>=0:
		var axis := Input.get_joy_axis(pad,JOY_AXIS_LEFT_X)
		if absf(axis)>0.14:
			steer = -signf(axis)*(absf(axis)-0.14)/0.86
		drive = maxf(drive,Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake,Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT))
		hand = hand or Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_STICK)
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_STICK):
			clutch = 1
	if rig_focused and not walker.on_foot and not rig.active.is_empty():
		var hw:=rig.sample(Input.get_joy_axis,Input.is_joy_button_pressed)
		if rig.steering_device()>=0 and (absf(hw.steer)>0.0 or steer==0.0): steer=hw.steer
		drive=maxf(drive,hw.gas)
		brake=maxf(brake,hw.brake)
		clutch=maxf(clutch,hw.clutch)
		rig.select_gate(sim,hw.gate)
		if rig_armed:
			var previous_status:=str(rig_feedback.status)
			# WinRT X is right-positive; the driving solver uses left-positive.
			rig_feedback.tick(dt,true,rig.steering_device(),-float(hw.steer),sim.speed,sim.grip,0.8 if sim.surface in ["Gravel","Grass"] else 0.12)
			rig_armed=rig_feedback.active
			if str(rig_feedback.status)!=previous_status: _vehicle_note(str(rig_feedback.status))
	if android_touch != null and not walker.on_foot:
		var touch: Vector3 = android_touch.sample(dt)
		drive = maxf(drive, touch.x)
		brake = maxf(brake, touch.y)
		if absf(touch.z) > 0.001:
			steer = touch.z
	if walker.on_foot:
		drive = 0.0
		brake = 1.0
		steer = 0.0
		hand = true
		var movement := Vector2(float(Input.is_key_pressed(action_keys[3]) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(action_keys[2]) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(action_keys[0]) or Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(action_keys[1]) or Input.is_key_pressed(KEY_DOWN)))
		if android_m4_enabled() and android_touch != null:
			movement = (movement + android_touch.walk_movement()).limit_length(1.0)
		walker.step(dt,movement,sim,terrain.active,_walk_blocked)
		_walk_view()
	if not _is_expansion():
		passengers.step(dt,walker.position if walker.on_foot else sim.position)
	walk_notice_time = maxf(0.0,walk_notice_time-dt)
	braking = brake
	weather.tick(dt)
	_sky_elapsed += dt
	# The clock and tyre contacts use fixed physics ticks; renderer/HUD work can be slower.
	if _sky_elapsed >= 0.12:
		_sky_elapsed = 0.0
		_refresh_climate()
	Alps.sample(sim,weather.wetness,weather.snow_cover,weather.temperature_c)
	var station := Alps.station(sim.position)
	ford.step(dt,_ford_depth_at(sim.position),sim.speed,sim.running or kit.crank > 0.0)
	if ford.flooded:
		sim.running = false
		kit.crank = 0.0
	var accessory := (4.0 if kit.wiper > 0 else 0.0) + (2.0 if kit.signal_dir != 0 else 0.0)
	mechanical.step(dt,sim.running,sim.rpm,sim.throttle,sim.speed,weather.temperature_c,kit.lights > 0,accessory)
	tyres.tick(dt,sim.speed,sim.surface,sim.slip,weather.temperature_c)
	sim.m7_engine_factor = mechanical.torque_factor()*tyres.power_modifier()
	for i in 4:
		sim.m7_tyre_factors[i] = tyres.grip_modifier(i)
	sim.grip *= ford.grip_multiplier
	if vehicle_profile.drive == "FWD":
		drive = ford.assisted_throttle(drive,sim.surface in ["Gravel","Grass"],sim.speed,maxf(absf(sim.slip[0]),absf(sim.slip[1])))
	if nav.fuel<=0:
		kit.crank = 0
		sim.running = false
	var previous_pos := sim.position
	if walker.on_foot:
		# The latched parking brake holds the exact car position while the
		# original engine, weather and electrical systems continue to tick.
		sim.speed = 0.0
		sim.lateral = 0.0
		sim.yaw_rate = 0.0
		sim.throttle = 0.0
		if sim.running:
			sim.powertrain(dt,0.0,1.0,false)
	else:
		sim.step(dt,drive,brake,steer,clutch,kit.crank>0,hand)
		sim.speed = move_toward(sim.speed,0.0,ford.drag_mps2*dt)
	if absf(sim.speed)>0.2:
		kit.door_open = false
	door.rotation.y = move_toward(door.rotation.y,1.1 if kit.door_open else 0.0,dt*2.6)
	glass.position.y = move_toward(glass.position.y,0.59 if kit.glass_down else 1.13,dt*0.5)
	var s := Alps.station(sim.position)
	if not walker.on_foot:
		terrain.constrain(sim,s)
	if not walker.on_foot and terrain.collision_wheel >= 0:
		tyres.impact(terrain.collision_wheel,terrain.collision_speed)
	_weather_exposure = Alps.weather_exposure(s,Alps.offset_at(sim.position,s))
	weather_audio.update_weather(dt,weather.rain*_weather_exposure,weather.snow*_weather_exposure,
		weather.fog,weather.wind*lerpf(0.14,1.0,_weather_exposure))
	_step_roads(dt, previous_pos, Alps.station(sim.position))
	var fill := Input.is_key_pressed(KEY_F) or _android_held("fuel")
	if android_m4_enabled() and android_touch != null and walker.on_foot:
		fill = fill or android_touch.walk_interacting()
	if walker.on_foot and (not fill or not _on_foot_at_pump()):
		walk_fuel_selected = false
	var previous_fuel: float = nav.fuel
	nav.update(sim,dt,fill and (not walker.on_foot or walk_fuel_selected))
	if mode_id == "career":
		if nav.fuel > previous_fuel:
			nav.fuel = previous_fuel + career.buy_fuel(nav.fuel - previous_fuel)
		career.observe_fines(enforcement.total_fines)
		career.record_drive(dt,sim.speed,s,sim.position,not walker.on_foot)
		career.tick(dt)
		garage_save_clock += dt
		if garage_save_clock >= 10.0:
			garage_save_clock = 0.0
			_store_current_garage()
	elif mode_id in ["road_trip","off_road"]:
		var progress: Dictionary = objectives.step(dt,s,Alps.offset_at(sim.position,s),sim.speed,sim.surface,ford.water_depth,walker.on_foot,ford.flooded)
		if not progress.is_empty():
			_save_mode()
	elif mode_id == "driving_school":
		if school.step(dt,previous_pos,sim.position,sim.speed,sim.running,sim.gear,drive,brake,steer,float(traffic.clock),walker.on_foot):
			career.record_completion("driving_school")
			_save_mode()
	_service_tick(dt,not walker.on_foot and (Input.is_key_pressed(KEY_Y) or _android_held("service")))
	terrain.load_at(s,nav.direction)
	sim.log_tick()
	kit.update(dt,sim,brake,not walker.on_foot and (Input.is_key_pressed(KEY_G) or _android_held("horn")))
	if android_sound != null:
		android_sound.sound_level = android_touch.sound_level
		android_sound.update_sound(dt, sim.running, kit.crank > 0.0, sim.rpm, sim.throttle, sim.speed, sim.surface, cockpit, android_sound.peaks(sim.slip), sim.vehicle_id)
	for lamp in brake_lamps:
		lamp.albedo_color = Color(2.8,0.16,0.06) if brake>0 else Color("a32317")

	wheel.basis = Basis(Vector3.RIGHT,1.25) * Basis(Vector3.UP,sim.rack*12.0)
	body.position = sim.position
	body.rotation = Vector3(sim.pitch+sim.grade,sim.yaw,-sim.roll)
	body.position.y = Alps.altitude(s)+sim.heave-(sim.pitch+sim.grade)*1.2
	if accessible.steady: accessible.update_view()
	for i in 4:
		var tire: Node3D = wheels[i]
		tire.position.y = (0.32 + float(vehicle_profile.radius) - 0.30 + sim.compression[i])/body.scale.y
		wheel_angles[i] = wrapf(wheel_angles[i]-sim.omega[i]*dt,-PI,PI)
		tire.basis = _m91_wheel_pose(i)
	M91Cockpit.update_instruments(m91_cockpit,sim.speed,sim.rpm,float(vehicle_profile.redline))
	if smoke and ticks == 180:
		print("GHATLINE_SMOKE ", body.position, " camera=", camera.current)
		get_tree().quit(0 if body.position.z < -8 and sim.rpm > 2500 and sim.running and camera.current else 5)

func _process(delta: float) -> void:
	mode_hud.visible = not android_m4_enabled() and mode_id != "free_roam" and driving and not walker.on_foot and remap < 0 and nav.mode != 1 and not capture
	if mode_hud.visible:
		mode_hud.text = career.summary() if mode_id == "career" else (school.hud_text() if mode_id == "driving_school" else objectives.summary())
		if mode_id in ["road_trip","off_road"] and not trip_store.warning.is_empty():
			mode_hud.text += "\n" + trip_store.warning
		var portal := get_viewport().get_visible_rect().size
		mode_hud.position = Vector2(maxf(12.0,portal.x - mode_hud.get_minimum_size().x - 15.0),12.0)
	if driving and remap < 0:
		precipitation.update_weather(delta,foot_camera if walker.on_foot else camera,weather.rain*_weather_exposure,weather.snow*_weather_exposure)
	walk_hud.visible = driving and walker.on_foot
	if walk_hud.visible:
		var offer := "" if _is_expansion() else passengers.prompt(true,walker.position,sim.position,sim.speed)
		walk_hud.text = "ON FOOT  |  Walk with left stick  •  Swipe right to look" if android_m4_enabled() else "ON FOOT  |  WASD / arrows  •  P enter  •  F interact"
		if not offer.is_empty():
			walk_hud.text += "\n" + offer
		if walk_notice_time > 0.0 and not walk_notice.is_empty():
			walk_hud.text += "\n" + walk_notice
	status_mechanical.visible = not android_drive and driving and not walker.on_foot and remap < 0 and nav.mode != 1 and not capture
	if status_mechanical.visible:
		var other := "  |  Ford %.2f m" % ford.water_depth if ford.water_depth > 0.02 else ""
		status_mechanical.text = "Coolant %.0f°C  •  Battery %.0f%%  •  %s%s" % [mechanical.coolant_c,mechanical.battery_soc*100.0,tyres.summary(),other]
		if ford.flooded:
			status_mechanical.text += "\nEngine flooded / dry out or recover"
		elif service_timer > 0.0:
			status_mechanical.text += "\n" + service_notice
		elif nav.near_pump and not sim.running:
			status_mechanical.text += "\nHold Y to service  •  Hold F to refuel"
	road_hud.visible = not android_drive and driving and not walker.on_foot and remap < 0 and nav.mode != 1
	if road_hud.visible:
		# Reserve the upper-left for instruments in cockpit; otherwise leave the
		# existing driving telemetry at the top and show rules below the road.
		var uv := get_viewport().get_visible_rect().size
		road_hud.position = Vector2(14, 14 if cockpit else maxf(14.0, uv.y - maxf(76.0,road_hud.size.y + 12.0)))
	nav.visible = not android_drive and driving and not walker.on_foot and remap<0
	if nav.visible:
		nav.scale = get_viewport().get_visible_rect().size/Vector2(854,480)
		nav.queue_redraw()
	cluster.visible = not android_drive and cockpit and driving and not walker.on_foot and remap<0 and nav.mode!=1
	hud.visible = not android_drive and driving and not walker.on_foot and not cluster.visible and (nav.mode!=1 or remap>=0)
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
	if selected_vehicle == "satpura":
		status += "  /  4H" if sim.four_wheel else "  /  2H"
	info.text = "%03d km/h    %s    %s    %s    %s%s\n%04d m   •   %d FPS   %.1f ms   %d draws    |    Esc menu" % [absf(sim.speed)*3.6,gear_name,status,mode,sim.surface,"   REC" if sim.record else "",kit.odometer,Engine.get_frames_per_second(),delta*1000,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	var passenger_status := "" if _is_expansion() else passengers.status()
	if not passenger_status.is_empty():
		info.text += "\n" + passenger_status
	if walk_notice_time > 0.0 and not walker.on_foot and not walk_notice.is_empty():
		info.text += "\n" + walk_notice
	if absf(sim.speed)<1 and not capture:
		info.text += "\n%s gas   %s brake   %s/%s steer   %s/%s shift   B reverse   C view\nM clutch mode   %s clutch   %s handbrake   F2 bind   R reset" % [OS.get_keycode_string(action_keys[0]),OS.get_keycode_string(action_keys[1]),OS.get_keycode_string(action_keys[2]),OS.get_keycode_string(action_keys[3]),OS.get_keycode_string(action_keys[6]),OS.get_keycode_string(action_keys[7]),OS.get_keycode_string(action_keys[4]),OS.get_keycode_string(action_keys[5])]
	if capture and Engine.get_process_frames() in [8,16,36,44,52,60,68,76,84,92]:
		var index := Engine.get_process_frames()
		var folder := OS.get_cmdline_user_args()[-1]
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(folder + "/view%d.png" % (index-12 if index>=36 else index))
		if result != OK or index == 92:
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
			var locations := {36:86,44:343,52:1012,60:1516,68:1640,76:3000,84:4900}
			place(locations[index],index==76)
			if index==84:
				nav.mode = 1
