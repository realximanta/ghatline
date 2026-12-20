extends Node
## Original phase-aligned PCM. Real RPM drives pitch; actual load and tyre
## surface drive the mix. The desktop keeps its original equipment audio.
const RATE := 24000
const FRAMES := 12000
const MUTE_DB := -70.0
var base := AudioStreamPlayer.new()
var intake := AudioStreamPlayer.new()
var tyres := AudioStreamPlayer.new()
var gains := Vector3.ZERO
var rpm_follow := 800.0
var sound_level := 1.0
var last_mix := Vector3.ZERO

func _ready() -> void:
	for p: AudioStreamPlayer in [base, intake, tyres]:
		p.volume_db = MUTE_DB
		add_child(p)
	base.stream = make_loop(0)
	intake.stream = make_loop(1)
	tyres.stream = make_loop(2)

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

func update_sound(dt: float, running: bool, cranking: bool, rpm: float, load: float, speed: float, surface: String, cockpit: bool) -> void:
	var desired := target_mix(running, cranking, load, speed, surface)
	if cockpit:
		desired *= Vector3(0.8, 0.69, 0.55)
	gains = gains.lerp(desired, 1.0 - exp(-dt * 9.0))
	last_mix = gains
	rpm_follow = lerpf(rpm_follow, maxf(rpm, 470.0), 1.0 - exp(-dt * 18.0))
	if DisplayServer.get_name() == "headless":
		return
	var pitch := clampf(rpm_follow / 2400.0, 0.22, 2.90)
	_apply(base, gains.x, pitch)
	_apply(intake, gains.y, pitch)
	_apply(tyres, gains.z, lerpf(0.7, 1.4, smoothstep(0.0, 30.0, absf(speed))))

func _apply(player: AudioStreamPlayer, gain: float, pitch: float) -> void:
	var mixed := sound_level * gain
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
	for player: AudioStreamPlayer in [base, intake, tyres]:
		player.stop()
