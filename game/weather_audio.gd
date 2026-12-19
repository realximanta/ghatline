extends Node
## Original procedural Alpine wind, rain on glass, and snow hush.
## Loops are baked once; normal gameplay changes only gains. No files or network.
const RATE := 12000
const PERIOD := [28157, 32983, 36479]
const LAYER_NAMES := ["Wind", "Rain", "Snow"]
const SILENT := 0.0006
static var _bank: Array[AudioStreamWAV] = []
var voices: Array[AudioStreamPlayer] = []
var gains := Vector3.ZERO
var enabled := true

func _ready() -> void:
	if _bank.is_empty():
		for i in 3:
			_bank.append(_make_loop(i))
	for i in 3:
		var player := AudioStreamPlayer.new()
		player.name = LAYER_NAMES[i]
		player.stream = _bank[i]
		player.volume_db = -80.0
		add_child(player)
		voices.append(player)

static func _make_loop(layer: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 74191 + layer * 957
	var length: int = PERIOD[layer]
	var pcm := PackedByteArray()
	pcm.resize(length * 2)
	var broad := 0.0
	var low := 0.0
	var smooth := 0.0
	var drip := 0.0
	var phase := 0.0
	var freq := 0.0
	for i in length:
		var noise := rng.randf_range(-1.0, 1.0)
		broad += 0.24 * (noise - broad)
		low += 0.035 * (noise - low)
		smooth += 0.08 * (low - smooth)
		var cycle := TAU * float(i) / float(length)
		var value := 0.0
		match layer:
			0:
				# Moving bands of low-frequency turbulence; no tonal oscillator.
				value = (0.70 + 0.20*sin(cycle) + 0.09*sin(3.0*cycle)) * (low*2.5 + 0.22*broad)
			1:
				# Continuous broadband rain under individual resonant raindrops.
				if rng.randf() < 0.004:
					drip = rng.randf_range(0.16, 0.60)
					freq = TAU * rng.randf_range(650.0, 1800.0) / RATE
					phase = 0.0
				value = (noise - broad)*0.19 + broad*0.35 + drip*sin(phase)
				phase += freq
				drip *= 0.968
			2:
				# Snow is quiet and dull, with high frequencies filtered out.
				value = (smooth*3.1 + low*0.17) * (0.70 + 0.21*sin(cycle*2.0))
		var fade := minf(1.0, minf(i / 96.0, (length - 1 - i) / 96.0))
		pcm.encode_s16(i*2, roundi(32767.0 * clampf(value * fade, -0.96, 0.96)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.stereo = false
	wave.data = pcm
	wave.loop_begin = 0
	wave.loop_end = length
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wave

static func mix_levels(rain: float, snow: float, fog: float, wind: float) -> Vector3:
	var r := clampf(rain, 0.0, 1.0)
	var s := clampf(snow, 0.0, 1.0)
	var f := clampf(fog, 0.0, 1.0)
	var w := clampf(wind, 0.0, 1.0)
	# Master headroom leaves the vehicle engine audible during heavy weather.
	return Vector3((0.15*w + 0.11*r*w)*(1.0-0.64*s)*(1.0-0.35*f), 0.45*r, 0.15*s)

func update_weather(dt: float, rain: float, snow: float, fog: float, wind: float, active := true) -> void:
	if not active or not enabled:
		silence()
		return
	if dt<=0.0 or voices.size()!=3:
		return
	var target := mix_levels(rain,snow,fog,wind)
	gains = gains.lerp(target, 1.0 - exp(-3.0*minf(dt, 0.25)))
	for i in 3:
		var g: float = gains[i]
		var player := voices[i]
		if g < SILENT:
			if player.playing:
				player.stop()
			continue
		player.volume_db = linear_to_db(g)
		if not player.playing:
			player.play()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		silence()

func silence() -> void:
	gains = Vector3.ZERO
	for player in voices:
		if player.playing:
			player.stop()
		player.volume_db = -80.0
