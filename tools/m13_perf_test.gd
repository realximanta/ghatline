extends SceneTree
const Samples=preload("res://m13_perf_samples.gd")
var checks:=0
var failures:=0
func ck(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("M13 performance: "+reason)
func _initialize()->void: run.call_deferred()
func run()->void:
	var math:=Samples.new()
	ck(math.summary().median_fps==null,"empty summary is not a fake FPS sample")
	for i in range(1,101): math.add(i,-1.0,-1.0,1.0)
	var summary:=math.summary()
	ck(summary.frame_interval_ms.p50==50.0 and summary.frame_interval_ms.p95==95.0 and summary.frame_interval_ms.p99==99.0,"nearest-rank percentiles")
	ck(summary.frames_over_50ms==50 and summary.main_viewport_render_gpu_ms==null,"missing GPU distinct from zero")
	ck(summary.physics_step_ms.samples==100 and summary.main_viewport_render_cpu_ms==null,"separate physics/cpu counters")
	math.add(-1.0,9,9,9)
	for i in Samples.CAP+3: math.add(16.0,1.0,2.0,1.0)
	ck(math.frames.size()==Samples.CAP and math.cpu.size()==Samples.CAP-100,"bounded per-frame capture")
	var scene=load("res://pass.tscn").instantiate()
	root.add_child(scene)
	var desk=scene.get_node("PerformanceDesk")
	desk.profile_path="user://m13-test-%d.cfg"%Time.get_ticks_usec()
	ck(desk._mounted and desk.opener.is_inside_tree(),"actual menu exposes display & performance")
	var prev:Control=desk.opener.get_node(desk.opener.focus_previous)
	var next:Control=desk.opener.get_node(desk.opener.focus_next)
	ck(prev.get_node(prev.focus_next)==desk.opener and next.get_node(next.focus_previous)==desk.opener,"keyboard focus traverses new button both ways")
	desk.set_preset(0,false)
	ck(is_equal_approx(root.scaling_3d_scale,1.0) and scene.precipitation.budget==1.0,"native retains approved visual defaults")
	var physics:=Engine.physics_ticks_per_second
	var wet:float=scene.weather.wetness
	var density:int=scene.traffic.density
	desk._preset.item_selected.emit(2)
	ck(is_equal_approx(root.scaling_3d_scale,0.67) and scene.precipitation.budget<0.50,"UI applies real 3D and particle budget")
	var cfg:=ConfigFile.new()
	ck(cfg.load(desk.profile_path)==OK and cfg.get_value("graphics","preset")==2,"UI preference persists")
	ck(physics==Engine.physics_ticks_per_second and wet==scene.weather.wetness and density==scene.traffic.density,"presets do not reduce mechanical, weather or traffic state")
	desk.set_preset(3,false)
	for n in 45: desk.observe_adaptive(.050)
	ck(desk.level==1,"transient misses do not downscale")
	for n in 30: desk.observe_adaptive(.050)
	ck(desk.level==2,"sustained frame misses reduce internal render scale")
	for n in 420: desk.observe_adaptive(.016)
	ck(desk.level==2,"recovery hysteresis prevents ping-pong")
	for n in 110: desk.observe_adaptive(.016)
	ck(desk.level==1,"sustained headroom restores one step")
	desk.set_preset(0,false)
	var stream=scene.terrain
	var start_count:int=stream.built
	var start_skips:int=stream.settled_skips
	var first=stream.active.values()[0][0]
	var start_cell:int=stream.last_cell
	for n in 800: stream.load_at(float(start_cell)*200+2)
	ck(stream.built==start_count and stream.settled_skips-start_skips==800 and first in stream.get_children(),"steady stream launches no new work")
	stream.load_at(float(start_cell)*200+2,-1,true)
	ck(stream.last_direction==-1 and stream.active.has(posmod(start_cell-4,60)),"reverse window still updates")
	desk.begin_capture()
	ck(desk.end_capture().is_empty(),"empty recording never exports invented metrics")
	scene.menu.launch.pressed.emit()
	var shortcut:=InputEventKey.new()
	shortcut.keycode=KEY_F9
	shortcut.pressed=true
	shortcut.ctrl_pressed=true
	Input.parse_input_event(shortcut)
	Input.flush_buffered_events()
	ck(desk._recording,"real Ctrl+F9 input starts capture")
	var released:=shortcut.duplicate() as InputEventKey
	released.pressed=false
	Input.parse_input_event(released)
	Input.flush_buffered_events()
	desk._warm_us=0
	for i in 5: await process_frame
	# Pause through the real menu; no menu or resumed-pause interval in sample.
	scene.handle(KEY_ESCAPE)
	await process_frame
	var n:int=desk._samples.frames.size()
	for i in 4: await process_frame
	ck(n>0 and desk._samples.frames.size()==n and desk._previous_us==0,"only driving frames recorded")
	var path:String=desk.end_capture()
	ck(path.begins_with("user://benchmarks/") and FileAccess.file_exists(path),"real scene writes local JSON")
	var r:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	ck(r.frame_interval_ms.samples==n and r.start.region=="val_sera" and r.finish.region=="val_sera","report has counted frames and route context")
	if DisplayServer.get_name()=="headless": ck(r.main_viewport_render_gpu_ms==null,"headless never reported as a GPU measurement")
	desk.start_benchmark()
	ck(desk.bench_active and scene.driving and scene.traffic.density==2 and scene.weather.preset=="Clear","standard route in playable scene, normal traffic, clear noon")
	desk.bench_tick=1499
	desk._physics_process(1.0/60.0)
	ck(desk.bench_phase==1 and scene.weather.hour==17.5,"repeatable dusk segment")
	desk.bench_tick=2999
	desk._physics_process(1.0/60.0)
	ck(desk.bench_phase==2 and scene.weather.preset=="Rain","repeatable rain segment")
	desk.end_capture()
	desk.set_physics_process(false)
	desk.bench_active=false
	scene.handle(KEY_ESCAPE)
	DirAccess.remove_absolute(desk.profile_path)
	# Let Godot's separate audio mixer consume the stop command before teardown.
	await create_timer(0.15).timeout
	scene.free()
	await process_frame
	print("M13 performance: %d/%d checks"%[checks-failures,checks])
	if failures==0: print("GHATLINE_M13_PERF_PASS")
	quit(0 if failures==0 else 1)
