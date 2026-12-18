extends SceneTree
const Audio := preload("res://weather_audio.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	call_deferred("test")

func test() -> void:
	var audio := Audio.new()
	root.add_child(audio)
	check(audio.voices.size()==3, "wind/rain/snow voices")
	check(audio.gains==Vector3.ZERO and not audio.voices[1].playing, "quiet on menu")
	var fingerprints := {}
	for voice in audio.voices:
		var wav: AudioStreamWAV = voice.stream
		var pcm := wav.data
		var samples := pcm.size()/2
		check(wav.loop_end==samples and wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.mix_rate==12000,"loop region and rate")
		check(pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"zero samples on both sides of seam")
		var power := 0.0
		for i in range(0,samples,8):
			power += pow(pcm.decode_s16(2*i)/32768.0,2)
		check(power/samples*8.0 > 0.0001,"non-silent PCM")
		fingerprints[pcm.hex_encode().sha256_text()]=true
	check(fingerprints.size()==3, "distinct source layers")
	check(Audio.mix_levels(0,0,0,0)==Vector3.ZERO, "no weather means silence")
	var storm := Audio.mix_levels(1,0,0,1)
	var snow := Audio.mix_levels(0,1,1,1)
	check(storm.y>storm.x and snow.z>snow.x and snow.y==0,"rain and snow have distinct mixes")
	check(storm.x+storm.y+storm.z<0.8 and Audio.mix_levels(8,0,-1,2)==storm,"weather headroom and clamping")
	audio.update_weather(1./60,1,0,0,1)
	check(audio.gains.y>0 and audio.gains.y<storm.y and audio.voices[1].playing,"rain starts and fades up")
	audio.update_weather(1./60,1,0,0,1,false)
	check(audio.gains==Vector3.ZERO and not audio.voices[1].playing,"pause stops all weather sound immediately")
	audio.update_weather(0.25,0,1,0,0.8)
	check(audio.voices[2].playing and not audio.voices[1].playing,"snow restarts without stale rain")
	audio.set_enabled(false)
	audio.update_weather(0.25,1,0,0,1)
	check(audio.gains==Vector3.ZERO and not audio.voices[0].playing and not audio.voices[2].playing,"disabled stays quiet")
	audio.set_enabled(true)
	audio.update_weather(0.25,1,0,0,1)
	for i in 200:
		audio.update_weather(1./60,0,0,0,0)
	check(not audio.voices[0].playing and not audio.voices[1].playing,"inaudible voices suspend after fade")
	audio.free()
	# Give the audio server time to drain stopped playbacks before teardown.
	await create_timer(0.35).timeout
	print("WEATHER_AUDIO_TEST ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
