extends SceneTree
## Integration checks for the shipped pass scene, not standalone replacements.
## Use a fresh XDG_DATA_HOME with -- --android-m3.

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("Android M3: " + label)

func send_touch(index: int, position: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	root.push_input(event, true)

func control_point(touch: Control, id: String) -> Vector2:
	var rect: Rect2 = touch.layout()[id]
	return rect.get_center() * touch.ui_scale()

func tap(touch: Control, id: String) -> void:
	var point := control_point(touch, id)
	send_touch(12, point, true)
	send_touch(12, point, false)
	await process_frame
	await process_frame

func run_tier(road: Node, env: Environment, bands: Array[MeshInstance3D], index: int) -> void:
	var size: Vector2i = [Vector2i(800, 360), Vector2i(1040, 468), Vector2i(1280, 576)][index]
	var far_plane: float = [320.0, 420.0, 530.0][index]
	expect(road.android_quality == index and root.content_scale_size == size, "tier %d uses its expected viewport size" % index)
	expect(is_equal_approx(road.camera.far, far_plane), "tier %d uses a bounded draw distance" % index)
	expect(root.msaa_3d == (Viewport.MSAA_2X if index == 2 else Viewport.MSAA_DISABLED), "tier %d limits multisampling to Detail" % index)
	expect(road.android_sun.shadow_enabled == (index > 0), "tier %d uses the proper shadow policy" % index)
	expect(not road.android_sun.shadow_enabled or road.android_sun.directional_shadow_max_distance < 75.0, "tier %d uses short-range shadows" % index)
	expect(env.tonemap_mode == (Environment.TONE_MAPPER_FILMIC if index > 0 else Environment.TONE_MAPPER_LINEAR), "tier %d uses its tone curve" % index)
	expect(env.adjustment_enabled == (index > 0) and (index == 0 or env.tonemap_exposure > 1.0), "tier %d uses its color grading setting" % index)
	expect(env.glow_enabled == (index == 2) and env.glow_intensity <= 0.20, "tier %d permits only low Detail glow" % index)
	expect(bands[0].visible and bands[1].visible == (index > 0), "tier %d selects near and far mountain layers" % index)

func _run() -> void:
	Input.use_accumulated_input = false
	root.size = Vector2i(1040, 468)
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	await process_frame
	var touch: Control = road.android_touch
	var scene_only: bool = road.android_m3_enabled()
	if not OS.get_cmdline_user_args().has("--android-m3"):
		var desktop := not OS.get_cmdline_user_args().has("--android-m1")
		expect(not scene_only and road.android_atmosphere == null, "non-M3 startup does not add the backdrop")
		expect((touch == null) == desktop, "desktop and legacy mobile startup remain separate")
		expect(not road.m91_exterior.has_node("AlpineCoachwork"), "mobile coachwork is absent outside M3")
		_finish("GHATLINE_ANDROID_M3_GATE_OK", road)
		return
	expect(scene_only and road.android_drive and road.selected_vehicle == "kaveri", "M3 boots into the Android Kaveri scene")
	expect(touch != null and not road.driving and not road.menu.visible, "desktop start menu is replaced by the touch start menu")
	var env: Environment = road.android_environment
	var atmosphere: Node3D = road.android_atmosphere
	if touch == null or env == null or atmosphere == null:
		expect(false, "missing integrated touch or atmosphere nodes")
		_finish("GHATLINE_ANDROID_M3_OK", road)
		return
	expect(env.background_mode == Environment.BG_SKY and env.sky != null and env.sky.sky_material is ProceduralSkyMaterial, "sky is driven by the procedural material")
	expect(env.fog_enabled and env.fog_density > 0.0, "distance fog is applied")
	expect(road.android_sun != null and road.android_sun.light_energy > 0.0 and road.android_sun.light_color.r > road.android_sun.light_color.b, "the single sunlight has a warm afternoon tone")
	expect(is_equal_approx(road.weather.hour, 16.5) and road.traffic.density == 0, "M3 starts in the clear fixed afternoon valley without adding traffic")
	var bands: Array[MeshInstance3D] = atmosphere.bands
	expect(bands.size() == 2, "exactly two static mountain mesh resources")
	if bands.size() != 2:
		_finish("GHATLINE_ANDROID_M3_OK", road)
		return
	var band_meshes: Array[Mesh] = []
	for band in bands:
		band_meshes.append(band.mesh)
		expect(band.mesh is ArrayMesh and band.mesh.get_surface_count() == 1, "mountain band is a single opaque surface")
		expect(band.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and band.get_child_count() == 0, "mountain band adds neither shadow casts nor collisions")
	expect(bands[0].get_aabb().size.x < bands[1].get_aabb().size.x, "the far silhouette is larger than the near silhouette")
	run_tier(road, env, bands, 1)
	await tap(touch, "quality")
	run_tier(road, env, bands, 2)
	await tap(touch, "quality")
	run_tier(road, env, bands, 0)
	await tap(touch, "quality")
	run_tier(road, env, bands, 1)
	expect(bands[0].mesh == band_meshes[0] and bands[1].mesh == band_meshes[1], "switching quality does not regenerate the mountain meshes")

	var trim := road.m91_exterior.get_node_or_null("AlpineCoachwork") as MeshInstance3D
	var stop := road.m91_exterior.get_node_or_null("HighMountStopLight") as MeshInstance3D
	expect(trim != null and trim.mesh is ArrayMesh and trim.mesh.get_surface_count() > 0, "coached exterior geometry is installed on the real car")
	expect(stop != null and stop.material_override == road.brake_lamps[0], "high-mounted lamp uses the actual brake material")
	expect(road.wheel.mesh is ArrayMesh and road.wheel.mesh.get_surface_count() >= 2, "textured multi-surface rim replaces the old steering mesh")
	var speedo := road.m91_cockpit.get_node_or_null("SpeedNeedle") as Node3D
	var tach := road.m91_cockpit.get_node_or_null("TachNeedle") as Node3D
	expect(speedo != null and tach != null, "live speed and tach needles remain in the mounted cockpit")
	var parked_speed_angle := speedo.rotation.z if speedo else 0.0
	var parked_tach_angle := tach.rotation.z if tach else 0.0
	expect(road.android_sound != null and not road.kit.use_stock_motor, "M2 audio remains active")
	await tap(touch, "launch")
	expect(road.driving and not road.hud.visible, "touch starts the ride without the desktop HUD")
	await tap(touch, "camera")
	expect(road.cockpit and road.camera.current, "touch view switches to the actual cockpit camera")
	var origin: Vector3 = road.sim.position
	var gas := control_point(touch, "gas")
	var brake := control_point(touch, "brake")
	var wheel := control_point(touch, "wheel")
	send_touch(0, gas, true)
	send_touch(1, wheel, true)
	drag(1, wheel - Vector2(42.0, 0.0) * touch.ui_scale())
	var left: Vector3 = touch.sample(0.05)
	expect(left.x > 0.0 and left.x < 1.0 and left.z > 0.0, "wheel and progressive throttle work at the same time")
	send_touch(1, wheel, false, true)
	for i in 240:
		await physics_frame
	expect(road.sim.running and absf(road.sim.speed) > 2.0 and road.sim.position.distance_to(origin) > 6.0, "the production simulation runs and drives down the route")
	expect(speedo != null and not is_equal_approx(speedo.rotation.z, parked_speed_angle), "speed needle follows the moving car")
	expect(tach != null and not is_equal_approx(tach.rotation.z, parked_tach_angle), "tach needle follows live RPM")
	expect(road.android_sound != null and road.android_sound.last_mix.x > 0.2, "acceleration drives the real audio mix")
	expect(bands[0].mesh == band_meshes[0] and bands[1].mesh == band_meshes[1], "movement reuses the same scenery geometry")
	var coast_color: Color = stop.material_override.albedo_color if stop != null else Color.BLACK
	var moving_speed: float = absf(road.sim.speed)
	send_touch(2, brake, true)
	var pedals: Vector3 = touch.sample(0.02)
	expect(pedals.x == 0.0 and pedals.y > 0.0, "touch brake overrides held accelerator")
	for i in 32:
		await physics_frame
	expect(absf(road.sim.speed) < moving_speed, "holding brake slows the real car")
	expect(stop != null and stop.material_override.albedo_color.r > coast_color.r + 0.5, "high-mounted lamp brightens in a real braking tick")
	await tap(touch, "pause")
	expect(not road.driving and touch.sample(0.01) == Vector3.ZERO, "pause clears the controls")
	expect(road.android_sound != null and road.android_sound.last_mix == Vector3.ZERO, "pause still silences Android audio")
	await tap(touch, "mode")
	expect(touch.steering_mode == 1, "button steering remains selectable")
	await tap(touch, "launch")
	var right := control_point(touch, "right")
	send_touch(3, right, true)
	expect(touch.sample(0.12).z < -0.1, "button steering reaches the real input layer")
	touch.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(not road.driving and touch.sample(0.01) == Vector3.ZERO, "app backgrounding pauses and clears held steering")
	_finish("GHATLINE_ANDROID_M3_OK", road)

func _finish(marker: String, road: Node) -> void:
	road.queue_free()
	await process_frame
	if failures.is_empty():
		print(marker, " ", checks)
	quit(0 if failures.is_empty() else 1)
