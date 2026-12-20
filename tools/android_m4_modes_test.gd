extends SceneTree
const Modes = preload("res://android_m4_modes.gd")
const Alps = preload("res://alps.gd")
var count := 0
var bad := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, name_: String) -> void:
	count += 1
	if not ok:
		bad += 1
		push_error(name_)

func make_road():
	var road = load("res://pass.tscn").instantiate()
	root.add_child(road)
	road.set_process(false)
	road.set_physics_process(false)
	return road

func park(road) -> void:
	road.sim.running = false
	road.kit.crank = 0.0
	road.sim.speed = 0.0
	road.sim.engine = 0.0
	if road.driving:
		road.handle(KEY_ESCAPE)

func _run() -> void:
	var r = make_road()
	var m = Modes.new(r)
	check(r.android_m4_enabled() and r.android_touch != null,"actual M4 mobile road scene")
	check(m.status().mode == "free_roam" and m.status().action.begins_with("Start"),"first entry")
	check(not m.select_mode(-1) and not m.select_mode(5), "reject unknown mode")
	check(not m.select_trip(0),"do not pick an inactive itinerary")
	check(m.launch() and r.mode_id == "free_roam" and r.driving and not r.career.active,"free roam")
	check(not m.cycle_mode(1) and not m.launch(),"no mid-drive changes")
	r.sim.speed = 8.0
	r.handle(KEY_ESCAPE)
	check(m.select_mode(1) and m.cycle_trip(1) and m.status().itinerary == "Bell Village","Bell selection")
	check(not m.select_trip(7) and m.status().trip == 1,"unknown trip ignored")
	check(not m.launch() and not r.driving and m.status().error.contains("Park") and r.mode_id == "free_roam","do not bypass moving guard")
	check(m.resume() and r.mode_id == "free_roam" and r.sim.speed == 8.0,"resume original after rejection")
	park(r)
	check(m.select_mode(1) and m.select_trip(0) and m.launch() and r.objectives.trip_id == 0,"Summit trip starts")
	check(m.status().summary.contains("Summit Lookout"),"live summit objective")
	park(r)
	check(m.select_mode(1) and m.select_trip(1) and m.launch() and r.objectives.trip_id == 1,"Bell itinerary starts")
	# Feed continuous legal travel, not a teleported checkpoint or stage override.
	var obj = r.objectives
	for s in range(381):
		obj.step(0.1,float(s),clampf(float(s-290)*0.2,0,9),10.0,"Asphalt",0)
	for i in 14: obj.step(0.1,380.0,9.0,0.0,"Asphalt",0)
	check(obj.stage == 1 and m.status().summary.contains("Pass tunnel"),"real Bell objective advances after forecourt stop")
	park(r)
	check(r.trip_store.checkpoint("road_trip",1).get("stage",-1) == 1,"actual pause banked stamp")
	check(m.select_mode(2) and m.launch() and r.mode_id == "off_road" and absf(Alps.station(r.sim.position)-2220.0)<1.0,"offroad game not label")
	check(m.status().summary.contains("Ridge Ford"),"offroad objective status")
	park(r)
	check(m.select_mode(3) and m.launch() and r.career.active and r.enforcement.enabled,"real offline economy active")
	check(m.status().summary.contains("parcel") and m.status().summary.contains("cr"),"actual wallet and job HUD")
	park(r)
	check(m.select_mode(4) and m.launch() and r.school.lesson == 0 and not r.career.active,"live school mode")
	check(m.status().summary.contains("School 1/3"),"actual lesson prompt")
	park(r)
	check(m.cycle_mode(1) and m.status().mode == "free_roam" and m.launch(),"cycling wraps correctly")
	park(r)
	check(r.select_region("lago_bruma"),"free roam allows expanded region")
	check(m.select_mode(1) and m.select_trip(1) and m.status().hint.contains("Val Sera"),"sport mode regional hint")
	check(m.launch() and r.Alps.region_title().contains("Val Sera") and r.objectives.stage == 1,"real return to Val Sera and checkpoint recovery")
	park(r)
	r.free()
	m = null
	r = make_road()
	m = Modes.new(r)
	check(m.select_mode(1) and m.select_trip(1) and m.launch() and r.objectives.stage==1,"cold restart reopens banked route")
	park(r)
	r.free()
	print("GHATLINE_ANDROID_M4_MODES_OK ",count) if bad==0 else print("GHATLINE_ANDROID_M4_MODES_FAIL ",bad,"/",count)
	quit(int(bad>0))
