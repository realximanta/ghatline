extends SceneTree
const Audio = preload("res://android_sound.gd")
var n := 0
var errors := 0
func check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		errors += 1
		push_error(what)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var mix := Audio.new()
	root.add_child(mix)
	for voice: AudioStreamPlayer in [mix.idle, mix.loaded, mix.scrub]:
		var wav := voice.stream as AudioStreamWAV
		check(wav != null, "Imported stock recording is available offline")
		if wav == null:
			continue
		check(wav.mix_rate == 24000 and not wav.stereo and wav.loop_end > 12000 and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Mono 24 kHz recording has real loop frames")
		var pb := wav.instantiate_playback()
		pb.start()
		var frames: PackedVector2Array = pb.mix_audio(1.0, 4096)
		var peak := 0.0
		for sample in frames: peak = maxf(peak, absf(sample.x))
		check(frames.size() == 4096 and peak > 0.02 and peak < 0.98, "Godot decoded audible non-clipping audio; this is not a hardware listening test")
		pb.stop()
	var at_idle := Audio.stock_targets(true, 850.0, 0.1, 0.0, "Dry", 1.0)
	var under_load := Audio.stock_targets(true, 3600.0, 0.9, 24.0, "Dry", 0.0)
	check(at_idle.x > 2.0 * at_idle.y and at_idle.z == 0.0, "A stationary idling car cannot squeal")
	check(under_load.x == 0.0 and under_load.y > 0.6, "High-load mix crossfades away from idle")
	check(Audio.stock_targets(true, 3600.0, 0.05, 24.0, "Dry", 0.0).y < 0.5 * under_load.y, "Lifting throttle lightens engine note")
	check(Audio.stock_targets(false, 850.0, 0.1, 0.0, "Dry", 0.0) == Vector3.ZERO, "Stopped engine and tyres fall silent")
	var dry := Audio.stock_targets(false, 0, 0.0, 18.0, "Dry", -0.8).z
	var wet := Audio.stock_targets(false, 0, 0.0, 18.0, "Wet", 0.8).z
	check(dry >= 0.55 and wet > 0 and wet < dry * 0.5, "Wheel lock can squeal engine-off, wet quieter than dry")
	check(Audio.stock_targets(true, 2200, 0.9, 21.0, "Gravel", 1.0).z == 0.0, "No asphalt rubber scrub on gravel")
	check(Audio.peaks([0.0,-0.2,-0.8,0.1]) == 0.8, "Peak slip uses both braking and spin")
	check(Audio._stock_loop("res://audio/m4/does-not-exist.wav") == null, "Missing optional recording preserves procedural fallback")
	mix.update_sound(0.4,true,false,3600,0.8,20,"Dry",false,0.85)
	check(mix.stock_gains.y > 0.5 and mix.stock_gains.z > 0.5, "Live mixer responds to the supplied simulation state")
	mix.update_sound(1.0,true,false,3200,0.6,20,"Dry",false,0.0,"satpura")
	check(mix.base.stream != mix.kaveri_fallback and mix.stock_gains.y < 0.001, "Other cars retain distinct drivetrain rather than borrowing petrol recording")
	mix.update_sound(1.0,true,false,850,0.0,0,"Dry",false,0.0,"kaveri")
	check(mix.base.stream == mix.kaveri_fallback and mix.stock_gains.x > 0.6, "Returning to Kaveri restores its recorded identity")
	mix.silence()
	check(mix.stock_gains == Vector3.ZERO and mix.last_mix == Vector3.ZERO, "Pause clears recorded and synthetic sound")
	mix.free()
	print("GHATLINE_ANDROID_M4_AUDIO_OK %d" % n if errors == 0 else "GHATLINE_ANDROID_M4_AUDIO_FAILED %d" % errors)
	quit(0 if errors == 0 else 1)
