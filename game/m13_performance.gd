extends Node

const Samples = preload("res://m13_perf_samples.gd")
const PROFILE_FILE := "user://m13-display.cfg"
const LABELS := ["Native (unchanged)", "Low", "Potato", "Adaptive · 30 FPS target"]
const SCALES := [1.0, 0.85, 0.67]
const WEATHER := [1.0, 0.72, 0.48]
const SAMPLE_WARMUP_US := 5_000_000
var profile_path := PROFILE_FILE
var preset := 0
var level := 0
var _window_time := 0.0
var _window_frames := 0
var _under_budget := 0
var _over_budget := 0
var _previous_us := 0
var _warm_us := 0
var _graphics := false
var _mounted := false
var _recording := false
var _samples := Samples.new()
var _scene: Node
var _dialog := AcceptDialog.new()
var _preset := OptionButton.new()
var _capture := Button.new()
var _hint := Label.new()
var _overlay := Label.new()
var _last_status_us := 0
var _last_report := ""
var _saved_context := {}
var bench_active := false
var bench_tick := 0
var bench_phase := 0
const BENCHMARK_TICKS := 60 * 75
const Alps = preload("res://alps.gd")
var opener := Button.new()

func _ready() -> void:
	_scene=get_parent()
	# Parent constructs its menu in its _ready, after scene children are ready.
	_scene.ready.connect(_mount,CONNECT_ONE_SHOT)

func _mount() -> void:
	_graphics=DisplayServer.get_name()!="headless"
	var config:=ConfigFile.new()
	var v:Variant=0
	if config.load(profile_path)==OK: v=config.get_value("graphics","preset",0)
	set_preset(int(v) if v is int and v>=0 and v<LABELS.size() else 0,false)
	# Keep the existing menu height at 480p. Move Exit beside the one new button.
	var box: Control=_scene.menu.launch.get_parent()
	var exit_button: Button
	for child in box.get_children():
		if child is Button and child.text=="Exit game": exit_button=child
	var predecessor: Control=_scene.menu.weather_effects
	if exit_button and not exit_button.focus_previous.is_empty():
		var existing:=exit_button.get_node_or_null(exit_button.focus_previous) as Control
		if existing: predecessor=existing
	var row:=HBoxContainer.new()
	box.add_child(row)
	opener.text="Display & performance"
	row.add_child(opener)
	if exit_button:
		exit_button.reparent(row)
		exit_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	opener.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Changing parent invalidates old relative focus paths; reconnect only the
	# original last two links and the new control. Leave other controls intact.
	if exit_button:
		predecessor.focus_next=predecessor.get_path_to(opener)
		opener.focus_previous=opener.get_path_to(predecessor)
		opener.focus_next=opener.get_path_to(exit_button)
		exit_button.focus_previous=exit_button.get_path_to(opener)
		exit_button.focus_next=exit_button.get_path_to(_scene.menu.launch)
		_scene.menu.launch.focus_previous=_scene.menu.launch.get_path_to(exit_button)
	add_child(_dialog)
	_dialog.title="Display & performance"
	_dialog.get_ok_button().text="Back"
	var controls:=VBoxContainer.new()
	_dialog.add_child(controls)
	for name_: String in LABELS: _preset.add_item(name_)
	_preset.select(preset)
	controls.add_child(_preset)
	controls.add_child(_capture)
	controls.add_child(_hint)
	_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x=340
	_capture.text="Record next drive"
	_preset.item_selected.connect(func(choice:int): set_preset(choice,true))
	_capture.pressed.connect(func():
		if _recording: end_capture()
		else: begin_capture()
		_refresh_hint())
	opener.pressed.connect(func():
		_refresh_hint()
		_dialog.popup_centered(Vector2i(396,240))
		_preset.grab_focus())
	var layer:=CanvasLayer.new()
	layer.layer=25
	add_child(layer)
	layer.add_child(_overlay)
	_overlay.position=Vector2(14,92)
	_overlay.add_theme_font_size_override("font_size",12)
	_overlay.add_theme_constant_override("outline_size",4)
	_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_overlay.hide()
	_mounted=true
	set_process(preset==3)
	set_physics_process(false)
	if OS.get_cmdline_user_args().has("--m13-benchmark"):
		start_benchmark.call_deferred()

## Opt-in, repeatable scenic traversal. The camera follows the player's actual
## car while terrain, traffic, weather, physics and cockpit resources remain
## live. Do not confuse its prescribed line with an input or dynamics test.
func start_benchmark() -> void:
	bench_active=true
	bench_tick=0
	bench_phase=0
	# Explicit, non-persistent benchmark defaults. Limit very fast machines so
	# a 75-second benchmark cannot exhaust the bounded frame buffer early.
	Engine.max_fps=120
	var sizes:=["854x480","960x540","1280x720"]
	var presets:=["native","low","potato","adaptive"]
	var size_index:=2
	var preset_index:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--m13-size=") and arg.trim_prefix("--m13-size=") in sizes: size_index=sizes.find(arg.trim_prefix("--m13-size="))
		if arg.begins_with("--m13-preset=") and arg.trim_prefix("--m13-preset=") in presets: preset_index=presets.find(arg.trim_prefix("--m13-preset="))
	_scene.menu.resize(size_index)
	set_preset(preset_index,false)
	_scene.menu.mode_select.select(0)
	_scene.menu.region_select.select(0)
	_scene.menu.vehicle_select.select(0)
	_scene.place(70.0)
	_scene.menu.weather_preset.select(0)
	_scene.weather.set_preset("Clear",true)
	_scene.weather.set_hour(12.0)
	_scene.weather.set_day_length(0.0)
	_scene.precipitation.set_enabled(true)
	_scene.set_traffic_density(2)
	_scene._refresh_climate()
	_scene.start()
	begin_capture()
	set_physics_process(true)

func _physics_process(_delta:float) -> void:
	if not bench_active: return
	# Schedule by simulation ticks, not render framerate; no instant terrain
	# rebuild per frame and no user controls/configuration files are changed.
	bench_tick+=1
	var s:=70.0+float(bench_tick)*0.44
	_scene.sim.position=Alps.point(s,2.0)
	_scene.sim.position.y=0.0
	_scene.sim.yaw=Alps.heading(s)
	_scene.sim.speed=22.0
	if bench_tick==60*25:
		bench_phase=1
		_scene.weather.set_hour(17.5)
		_scene._refresh_climate()
	elif bench_tick==60*50:
		bench_phase=2
		_scene.weather.set_preset("Rain",true)
		_scene.menu.weather_preset.select(1)
		_scene._refresh_climate()
	elif bench_tick>=BENCHMARK_TICKS:
		bench_active=false
		set_physics_process(false)
		var path:=end_capture()
		# Give the audio mixer time to release current weather/engine streams.
		_scene.driving=false
		_scene.kit.silence()
		_scene._pause_weather()
		await get_tree().create_timer(0.20).timeout
		get_tree().quit(0 if not path.is_empty() else 1)

func _refresh_hint() -> void:
	var adapter:=RenderingServer.get_video_adapter_name() if _graphics else "headless"
	var suggested:= "Try Potato at 854×480 for Intel HD 4600; then try 720p Low." if "4600" in adapter else "Start native. If frames stutter, try Low or Adaptive."
	_hint.text="%s\n%s\nCtrl+F9 starts/stops recording. Only active driving counts; first 5 seconds warm up." % [adapter,suggested]
	if not _last_report.is_empty(): _hint.text+="\n"+_last_report

func set_preset(choice:int, save:bool=true) -> void:
	preset=clampi(choice,0,LABELS.size()-1)
	_window_time=0.0
	_window_frames=0
	_under_budget=0
	_over_budget=0
	_apply_level(1 if preset==3 else preset)
	if _mounted:
		_preset.select(preset)
		set_process(_recording or preset==3)
	_previous_us=0
	if save:
		var config:=ConfigFile.new()
		config.set_value("graphics","preset",preset)
		if config.save(profile_path)!=OK: _last_report="Could not save the display preference."

func _apply_level(value:int) -> void:
	level=clampi(value,0,SCALES.size()-1)
	get_viewport().scaling_3d_scale=SCALES[level]
	_scene.precipitation.budget = (preload("res://android_m4_world_options.gd").particle_budget(_scene.android_quality)
		if _scene.has_method("android_m4_enabled") and _scene.android_m4_enabled() else WEATHER[level])

## Only sustained misses change quality. Twice as much headroom is required
## before upscaling; VSync capped at 30 never oscillates around 33.3 ms.
func observe_adaptive(seconds: float) -> void:
	if preset!=3 or seconds<=0: return
	_window_time+=minf(seconds,0.25)
	_window_frames+=1
	if _window_time < 1.0: return
	var ms:=1000.0*_window_time/_window_frames
	_over_budget=_over_budget+1 if ms>37.0 else 0
	_under_budget=_under_budget+1 if ms<25.0 else 0
	_window_time=0.0
	_window_frames=0
	if _over_budget>=3 or _under_budget>=8:
		_apply_level(level+1 if _over_budget>=3 else level-1)
		_over_budget=0
		_under_budget=0

func _input(event:InputEvent) -> void:
	if _mounted and _scene.remap<0 and not _dialog.visible and event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode==KEY_F9:
		if _recording: end_capture()
		else: begin_capture()
		get_viewport().set_input_as_handled()

func _context() -> Dictionary:
	var window:=get_window()
	return {"platform":OS.get_name(),"engine":Engine.get_version_info().string,
		"renderer":RenderingServer.get_current_rendering_method() if _graphics else "headless",
		"adapter":RenderingServer.get_video_adapter_name() if _graphics else null,
		"processor":OS.get_processor_name(),"logical_cpus":OS.get_processor_count(),
		"output_px":[window.size.x,window.size.y],"logical_px":[get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y],
		"frame_cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode() if _graphics else null,
		"preset":LABELS[preset],"region":_scene.nav.region,"car":_scene.selected_vehicle,
		"mode":_scene.mode_id,"traffic_density":_scene.traffic.density,"weather":_scene.menu.weather_preset.selected,"hour":_scene.weather.hour}

func begin_capture() -> void:
	_samples=Samples.new()
	_warm_us=SAMPLE_WARMUP_US
	_previous_us=0
	_last_status_us=0
	_saved_context=_context()
	_recording=true
	_last_report=""
	_capture.text="Stop and save recording"
	if _graphics: RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	set_process(true)

func end_capture() -> String:
	if not _recording: return ""
	_recording=false
	_previous_us=0
	if _graphics: RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),false)
	_overlay.hide()
	_capture.text="Record next drive"
	set_process(preset==3)
	if _samples.frames.is_empty():
		_last_report="No samples after warmup. Drive longer before stopping."
		return ""
	var folder:="user://benchmarks"
	var name_:=Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_usec())+".json"
	var path:=folder+"/"+name_
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		_last_report="Could not create local benchmark folder."
		return ""
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		_last_report="Could not open local benchmark file."
		return ""
	var result:Dictionary=_samples.summary()
	if not _graphics:
		result["median_fps"]=null
		result["p99_interval_equivalent_fps"]=null
	result["schema"]=1
	result["scenario"]="val-sera-scenic-v1" if bench_tick>0 else "manual-drive"
	result["start"]=_saved_context
	result["finish"]=_context()
	result["note"]="Monotonic frame intervals; GPU and render CPU measure the main viewport only, not mirrors. Static/renderer memory are not Windows working set or shared GPU usage. Null means unavailable."
	f.store_string(JSON.stringify(result,"  "))
	f.flush()
	var error:=f.get_error()
	f.close()
	if error!=OK:
		_last_report="Could not finish writing benchmark."
		return ""
	_last_report="Saved in user://benchmarks/"+name_
	print("GHATLINE_M13_REPORT ",ProjectSettings.globalize_path(path))
	return path

func _process(_delta:float) -> void:
	if not _mounted: return
	if not _scene.driving or _scene.remap>=0 or (_graphics and not get_window().has_focus()):
		_previous_us=0
		_overlay.hide()
		return
	var now:=Time.get_ticks_usec()
	var previous:=_previous_us
	_previous_us=now
	if previous==0: return
	var elapsed_us:=now-previous
	var ms:=elapsed_us/1000.0
	observe_adaptive(ms*0.001)
	if not _recording: return
	if _warm_us>0:
		_warm_us-=elapsed_us
	else:
		var cpu:=-1.0
		var gpu:=-1.0
		if _graphics:
			var rid:=get_viewport().get_viewport_rid()
			cpu=RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		_samples.add(ms,cpu,gpu,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		_samples.active_peak=maxi(_samples.active_peak,_scene.terrain.active.size())
		_samples.jobs_peak=maxi(_samples.jobs_peak,_scene.terrain.pending.size())
		_samples.traffic_peak=maxi(_samples.traffic_peak,_scene.traffic.cars.size())
		_samples.draws_peak=maxi(_samples.draws_peak,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_samples.static_peak=maxi(_samples.static_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		_samples.available_video_peak=maxi(_samples.available_video_peak,int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
		_samples.scale_floor=minf(_samples.scale_floor,SCALES[level])
	if now-_last_status_us>250000:
		_last_status_us=now
		if _warm_us>0:
			_overlay.text="PERF • warming up"
		else:
			var cpu_text:="n/a" if _samples.cpu.is_empty() else "%.1f"%_samples.cpu[-1]
			var gpu_text:="n/a" if _samples.gpu.is_empty() else "%.1f"%_samples.gpu[-1]
			var physics_text:="n/a" if _samples.physics.is_empty() else "%.1f"%_samples.physics[-1]
			_overlay.text="PERF • %.1f ms | render CPU %s / GPU %s ms | physics %s ms\n%d cars | %d cells / %d jobs | Ctrl+F9 saves"%[ms,cpu_text,gpu_text,physics_text,_scene.traffic.cars.size(),_scene.terrain.active.size(),_scene.terrain.pending.size()]
		_overlay.visible=not _scene.capture
	if _samples.frames.size()>=Samples.CAP: end_capture()
