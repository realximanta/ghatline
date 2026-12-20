extends SceneTree

const Tuning = preload("res://android_drive_tuning.gd")
const Audio = preload("res://android_sound.gd")
var total := 0
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	total += 1
	if not ok:
		failed = true
		push_error(detail)

func tap(touch: Control, id: String) -> void:
	var p: Vector2 = touch.layout()[id].get_center() * touch.ui_scale()
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 12
		e.pressed = down
		e.position = p
		root.push_input(e, true)
	await process_frame
	await process_frame

func _run() -> void:
	root.size = Vector2i(1040,468)
	check(Tuning.steering_target(0.01, 0.0, 1.0) == 0.0, "Small touch jitter is ignored")
	check(Tuning.steering_target(0.4, 0.0, 1.0) < 0.35, "Progressive wheel response near centre")
	check(Tuning.steering_target(1.0, 1.0, 1.0) > 0.98, "Full steering lock at low speed")
	check(Tuning.steering_target(1.0, 30.0, 1.4) < 0.63, "Speed cap also applies to high sensitivity")
	check(is_equal_approx(Tuning.steering_target(-0.65, 20.0, 1.0), -Tuning.steering_target(0.65, 20.0, 1.0)), "Both directions are symmetric")
	var steer := 0.0
	for i in 60:
		steer = Tuning.ramp(steer, 1.0, 1.0 / 60.0, 11.0, 4.6)
	check(steer > 0.98 and steer <= 1.0, "Input reaches its target without overshoot")
	check(Tuning.ramp(0.8, 0.0, 1.0 / 60.0, 13.0, 4.6) > 0.7, "Release recentres gradually, not in one frame")
	check(Audio.target_mix(false, false, 1.0, 0.0, "Asphalt") == Vector3.ZERO, "Stationary shutdown leaves no engine or road sound")
	check(Audio.target_mix(true, false, 0.9, 18.0, "Asphalt").y > Audio.target_mix(true, false, 0.1, 18.0, "Asphalt").y * 3.0, "Distinct intake layer under load")
	check(Audio.target_mix(true, false, 0.3, 20.0, "Gravel").z > Audio.target_mix(true, false, 0.3, 20.0, "Asphalt").z, "Gravel adds rolling noise")
	var peaks := []
	for n in 3:
		var wav := Audio.make_loop(n)
		var peak := 0
		for i in range(0, wav.data.size(), 2):
			peak = maxi(peak, absi(wav.data.decode_s16(i)))
		peaks.append(peak)
		check(wav.loop_end == 12000 and peak > 1500 and peak < 32000, "Loop %d is non-silent and not clipped" % n)
		check(absi(wav.data.decode_s16(0) - wav.data.decode_s16(wav.data.size()-2)) < 8500, "Loop %d is continuous at the seam" % n)
	check(peaks[0] != peaks[1] and peaks[1] != peaks[2], "Audio layers are distinct")
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	await process_frame
	var touch: Control = road.android_touch
	check(touch != null and road.android_sound != null and not road.kit.use_stock_motor, "Mobile audio replaces only the stock motor")
	if touch == null:
		quit(1)
		return
	check(road.android_quality == 1 and root.content_scale_size == Vector2i(1040,468), "Balanced mode is the default")
	await tap(touch, "quality")
	check(road.android_quality == 2 and root.content_scale_size == Vector2i(1280,576) and root.msaa_3d == Viewport.MSAA_2X and road.android_sun.shadow_enabled, "Detail adds resolution, MSAA and shadows")
	await tap(touch, "quality")
	check(road.android_quality == 0 and root.content_scale_size == Vector2i(800,360) and not road.android_sun.shadow_enabled, "Eco reduces pixel and shadow budgets")
	await tap(touch, "sound")
	await tap(touch, "launch")
	check(road.driving and is_equal_approx(touch.sound_level, 0.55), "Sound setting and start button work at the changed scale")
	var gas: Vector2 = touch.layout().gas.get_center()
	var brake: Vector2 = touch.layout().brake.get_center()
	touch.press_at(0, gas)
	var first: Vector3 = touch.sample(1.0 / 60.0)
	check(first.x > 0.0 and first.x < 0.12, "Throttle is feathered rather than binary")
	for i in 245:
		await physics_frame
	check(road.sim.running and absf(road.sim.speed) > 2.0 and road.android_sound.last_mix.x > 0.2, "Live drive reaches speed and feeds the audio mixer")
	touch.press_at(1, brake)
	var pedals: Vector3 = touch.sample(1.0 / 60.0)
	check(pedals.x == 0.0 and pedals.y > 0.0, "Brake application cuts throttle immediately")
	await tap(touch, "pause")
	check(not road.driving and road.android_sound.last_mix == Vector3.ZERO and touch.sample(0.01) == Vector3.ZERO, "Pause silences the new mix and clears held inputs")
	var cfg := ConfigFile.new()
	check(cfg.load("user://android-touch.cfg") == OK and cfg.get_value("drive", "quality") == 0 and is_equal_approx(cfg.get_value("drive", "sound_level"), 0.55), "Graphics and sound settings persist")
	if not failed:
		print("GHATLINE_ANDROID_M2_OK ", total)
	road.queue_free()
	await process_frame
	quit(1 if failed else 0)
