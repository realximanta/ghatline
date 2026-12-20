extends SceneTree
const PerfButton=preload("res://android_m4_perf.gd")
var n:=0
var bad:=0
func _initialize() -> void:
	test.call_deferred()
func ok(value: bool, label: String) -> void:
	n+=1
	if not value:
		bad+=1
		printerr("FAIL: ",label)
func test() -> void:
	root.size=Vector2i(1040,468)
	var road: Node=load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	var shell: Control=road.android_touch
	var parent: Control=shell.m4_menu
	var rec = parent.get_node_or_null("M4FrameTest")
	if rec == null:
		# Standalone adapter coverage before integration; CI reuses the mounted button.
		rec = PerfButton.new()
		rec.setup(road)
		parent.add_child(rec)
	rec.report_path="user://m4-frame-perf-test-%d.json" % Time.get_ticks_usec()
	var btn: Button=parent.buttons.launch
	ok(not rec.is_processing() and not FileAccess.file_exists(rec.report_path),"opt in only")
	ok(not rec.get_global_rect().intersects(btn.get_global_rect()),"drive control not covered")
	var pt:Vector2=rec.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventScreenTouch.new(); e.index=22; e.pressed=down;e.position=pt;root.push_input(e,true)
	ok(rec.phase==PerfButton.Phase.ARMED,"arm via native screen tap")
	rec.observe(1_000_000,false)
	ok(rec._samples==null,"menu frames excluded")
	rec.observe(2_000_000,true)
	rec.observe(4_999_999,true)
	ok(rec._samples.frames.is_empty(),"warmup omitted")
	var time:=5_000_000
	rec.observe(time,true)
	for us in [20_000,30_000,33_333,40_000,60_000]:
		time+=us;rec.observe(time,true)
	rec.observe(time+88_000,false)
	var r:Dictionary=rec.result
	ok(r.frame_interval_ms.samples==5,"pause not sampled")
	ok(is_equal_approx(r.frame_interval_ms.p50,33.333) and r.frame_interval_ms.p95==60,"real monotonic percentiles")
	ok(r.over_50_ms==1 and r.end_reason=="paused","strict spike count")
	ok(r.context.quality=="Balanced" and r.context.region=="val_sera","route metadata")
	ok(not rec.is_processing() and FileAccess.file_exists(rec.report_path),"local saved/off")
	rec.result={};rec._load_report()
	ok(rec.result.frame_interval_ms.samples==5,"reload saved summary")
	rec._toggle();rec.observe(20_000_000,true);rec.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(rec.phase==PerfButton.Phase.OFF,"background not a giant frame")
	DirAccess.remove_absolute(rec.report_path)
	road.queue_free()
	await process_frame
	if bad==0: print("GHATLINE_ANDROID_M4_PERF_OK ",n)
	quit(0 if bad==0 else 1)
