extends RefCounted
## Original compact PCM loops, synthesised once per selection and cached.
## The existing motor player controls engine starts/stops, throttle gain and
## pitch (actual rpm / 2400); horns, wet ambience and user mixer are untouched.
const RATE := 24000
const FRAMES := 12000
static var _cache := {}

static func for_profile(profile_id: String, stock: AudioStream) -> AudioStream:
	if profile_id not in ["nilgiri", "satpura", "konkan"]:
		return stock
	if not _cache.has(profile_id):
		_cache[profile_id] = _make(profile_id)
	return _cache[profile_id]

static func _make(id: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	var pcm := PackedByteArray()
	pcm.resize(2 * FRAMES)
	# Four-stroke I4 at 2400 rpm: 40 rotations/s, 20 cycles/s and
	# 80 firings/s. Unequal accents across the four cylinders prevent
	# a perfectly regular electric buzz; frequencies loop phase-coherently.
	var is_diesel := id == "satpura"
	var sport := id == "konkan"
	for i in FRAMES:
		var turn := TAU * 40.0 * float(i) / RATE
		var fire := turn * 2.0
		var exhaust: float
		var intake: float
		var mechanical: float
		if is_diesel:
			# Low exhaust, distinctly percussive injection knock. Ring and
			# amplitude modulation are band limited; no random loop seams.
			var impulse := pow(0.5 + 0.5*cos(fire - 0.4), 5.0)
			exhaust = 0.37*sin(fire) + 0.16*sin(fire*2 - 0.6) + 0.10*sin(turn)
			intake = 0.060*sin(fire*3 + 0.22) + 0.047*sin(fire*5 + 1.15)
			mechanical = impulse * (0.16*sin(fire*9) + 0.09*sin(turn*27 + 0.4) + 0.04*sin(turn*39))
		elif sport:
			# Higher nasal induction rasp for the light hatch, not higher
			# fixed pitch: the actual crank still determines every pulse.
			exhaust = 0.20*sin(fire) + 0.20*sin(fire*2 + 0.44) + 0.12*sin(fire*3 - 0.32)
			intake = 0.13*sin(fire*5 - 0.23) + 0.075*sin(fire*7 + 0.73)
			mechanical = (0.58 + 0.42*cos(turn)) * (0.055*sin(fire*11) + 0.035*sin(fire*13 + 0.35))
		else:
			# Milder crossover petrol: rounded firing note, smooth intake
			# and relatively soft valve gear compared with the other two.
			exhaust = 0.30*sin(fire) + 0.17*sin(fire*2 - 0.40) + 0.09*sin(fire*3 - 0.28)
			intake = 0.070*sin(fire*4 + 1.10) + 0.040*sin(fire*6 - 0.55)
			mechanical = (0.62 + 0.38*cos(turn)) * (0.04*sin(fire*8 + 0.28) + 0.025*sin(turn*19))
		var balance := 0.94 + 0.04*cos(0.5*turn + 0.5) + 0.02*cos(turn)
		var sample := balance * (exhaust + intake + mechanical)
		pcm.encode_s16(i*2, roundi(32767.0 * clampf(sample, -0.97, 0.97)))
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = FRAMES
	return wav
