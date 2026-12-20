extends Node
## Mobile-only mix: recorded petrol idle, a stock engine loop and recorded rubber scrub,
## supplemented by M2's procedural intake and rolling bed. Desktop audio is separate.
const RATE := 24000
const FRAMES := 12000
const MUTE_DB := -70.0
var base := AudioStreamPlayer.new()
var intake := AudioStreamPlayer.new()
var tyres := AudioStreamPlayer.new()
const STOCK_IDLE := "res://audio/m4/idle.wav"
const STOCK_LOAD := "res://audio/m4/under_load.wav"
const STOCK_SCRUB := "res://audio/m4/tyre_scrub.wav"
var idle := AudioStreamPlayer.new()
var loaded := AudioStreamPlayer.new()
var scrub := AudioStreamPlayer.new()
const FleetTones = preload("res://m9_engine_tones.gd")
var active_vehicle := "kaveri"
var kaveri_fallback: AudioStream
var stock_gains := Vector3.ZERO
var gains := Vector3.ZERO
var rpm_follow := 800.0
var sound_level := 1.0
var last_mix := Vector3.ZERO

func _ready() -> void:
	for p: AudioStreamPlayer in [base, intake, tyres, idle, loaded, scrub]:
		p.volume_db = MUTE_DB
		add_child(p)
	kaveri_fallback = make_loop(0)
	base.stream = kaveri_fallback
	intake.stream = make_loop(1)
	tyres.stream = make_loop(2)
	idle.stream = _stock_loop(STOCK_IDLE)
	loaded.stream = _stock_loop(STOCK_LOAD)
	scrub.stream = _stock_loop(STOCK_SCRUB)

static func _stock_loop(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path):
		return null
	var wav := load(path) as AudioStreamWAV
	if wav == null or wav.get_length() <= 0.0:
		return null
	# The import is mono PCM16; end is EXCLUSIVE and is measured in sample frames.
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	return wav

static func peaks(wheel_slip: Array) -> float:
	var maximum := 0.0
	for slip: float in wheel_slip:
		maximum = maxf(maximum, absf(slip))
	return maximum

static func stock_targets(running: bool, rpm: float, load_value: float, speed: float, surface: String, slip: float) -> Vector3:
	var rev := smoothstep(1100.0, 2900.0, rpm)
	var load_factor := clampf(load_value, 0.0, 1.0)
	# A lightly coasting engine and a full-throttle pull do not have the same voice.
	var idle_gain := (1.0 - rev) * lerpf(0.64, 0.48, load_factor) if running else 0.0
	var loaded_gain := (0.12 + 0.88 * rev) * lerpf(0.23, 0.72, load_factor) if running else 0.0
	# Use actual wheel slip on asphalt, not steering-button position or a random timer.
	var bite := smoothstep(0.17, 0.72, absf(slip)) * smoothstep(2.0, 9.0, absf(speed))
	var road := 1.0 if surface in ["Dry", "Asphalt"] else (0.38 if surface == "Wet" else 0.0)
	return Vector3(idle_gain, loaded_gain, bite * road * 0.60)

static func make_loop(layer: int) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(FRAMES * 2)
	for i in FRAMES:
		# Ten complete four-stroke cycles at the reference 2400 rpm.
		var cycle := TAU * 20.0 * float(i) / RATE
		var firing := cycle * 4.0
		var uneven := 1.0 + 0.13 * sin(cycle + 0.2) + 0.09 * cos(cycle * 2.0)
		var exhaust := 0.22 * sin(firing - 0.45) + 0.25 * sin(firing * 2.0) + 0.13 * sin(firing * 3.0 + 0.62)
		exhaust += 0.10 * sin(firing * 4.0 - 0.60) + 0.055 * sin(firing * 6.0 + 0.3)
		var pulse := pow(0.5 + 0.5 * cos(firing - 0.65), 4.0)
		var rasp := 0.10 * sin(firing * 3.0 - 0.53) + 0.18 * sin(firing * 5.0 + 0.88) + 0.12 * sin(firing * 7.0 + 0.41)
		rasp += pulse * (0.10 * sin(firing * 11.0 - 0.11) + 0.065 * sin(cycle * 47.0))
		var road_noise := 0.0
		if layer == 2:
			for k in range(4, 20):
				var order := float(k * 7 + (k * k) % 11)
				road_noise += sin(cycle * order + float(k * k) * 2.127) * 0.032
			road_noise += 0.07 * sin(cycle * 9.0) + 0.04 * sin(cycle * 13.0 + 0.7)
		var value := uneven * exhaust if layer == 0 else (uneven * rasp if layer == 1 else road_noise)
		pcm.encode_s16(i * 2, roundi(clampf(value, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = FRAMES
	return wav

static func target_mix(running: bool, cranking: bool, load: float, speed: float, surface: String) -> Vector3:
	var bite := clampf(load, 0.0, 1.0)
	var roll := smoothstep(0.8, 31.0, absf(speed))
	var rough := surface in ["Gravel", "Grass"]
	return Vector3(
		(0.34 + 0.16 * bite) if running else (0.27 if cranking else 0.0),
		(0.05 + 0.39 * bite) if running else 0.0,
		roll * (0.31 if rough else 0.18)
	)

func update_sound(dt: float, running: bool, cranking: bool, rpm: float, load: float, speed: float, surface: String, cockpit: bool, wheel_slip: float = 0.0, vehicle_id: String = "kaveri") -> void:
	if vehicle_id != active_vehicle:
		active_vehicle = vehicle_id
		base.stream = FleetTones.for_profile(vehicle_id, kaveri_fallback)
	var desired := target_mix(running, cranking, load, speed, surface)
	if cockpit:
		desired *= Vector3(0.8, 0.69, 0.55)
	gains = gains.lerp(desired, 1.0 - exp(-dt * 9.0))
	last_mix = gains
	var stock := stock_targets(running, rpm, load, speed, surface, wheel_slip)
	if vehicle_id != "kaveri":
		stock.x = 0.0
		stock.y = 0.0
	if cockpit:
		stock *= Vector3(0.80, 0.70, 0.46)
	stock_gains = stock_gains.lerp(stock, 1.0 - exp(-dt * 12.0))
	rpm_follow = lerpf(rpm_follow, maxf(rpm, 470.0), 1.0 - exp(-dt * 18.0))
	if DisplayServer.get_name() == "headless":
		return
	var pitch := clampf(rpm_follow / 2400.0, 0.22, 2.90)
	# Retain the complete original voice if either stock engine source is unavailable.
	var has_stock := idle.stream != null and loaded.stream != null and running and vehicle_id == "kaveri"
	_apply(base, gains.x * (0.26 if has_stock else 1.0), pitch)
	_apply(idle, stock_gains.x if has_stock else 0.0, clampf(rpm_follow / 880.0, 0.76, 1.85))
	_apply(loaded, stock_gains.y if has_stock else 0.0, clampf(rpm_follow / 2850.0, 0.64, 1.86))
	_apply(scrub, stock_gains.z, lerpf(0.86, 1.12, smoothstep(3.0, 36.0, absf(speed))))
	_apply(intake, gains.y, pitch)
	_apply(tyres, gains.z, lerpf(0.7, 1.4, smoothstep(0.0, 30.0, absf(speed))))

func _apply(player: AudioStreamPlayer, gain: float, pitch: float) -> void:
	var mixed := clampf(sound_level, 0.0, 1.0) * gain if player.stream != null else 0.0
	if mixed < 0.001:
		if player.playing:
			player.stop()
		return
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(mixed)
	if not player.playing:
		player.play()

func silence() -> void:
	gains = Vector3.ZERO
	last_mix = Vector3.ZERO
	stock_gains = Vector3.ZERO
	for player: AudioStreamPlayer in [base, intake, tyres, idle, loaded, scrub]:
		player.stop()
