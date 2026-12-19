extends SceneTree
const Store=preload("res://m13_trip_store.gd")
const Career=preload("res://m10_career.gd")
var checks:=0
var failures:=0
var paths:Array[String]=[]
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok: failures+=1; printerr("FAIL M13 QA ",label)
func path(tag:String) -> String:
	var p:="user://m13-qa-%s-%d-%d"%[tag,OS.get_process_id(),Time.get_ticks_usec()]
	paths.append(p); return p
func put(p:String,text:String) -> void:
	var f:=FileAccess.open(p,FileAccess.WRITE); f.store_string(text); f.close()
func write_slot(stage:int,route:="road_trip",trip:=0) -> Dictionary:
	return {"v":1,"mode":route,"trip":trip,"stage":stage}
func choose(s,mode:int,trip:int) -> void:
	s.menu.trip_select.select(trip)
	s.menu.mode_select.select(mode)
	s.menu.mode_select.item_selected.emit(mode)
	s.menu.launch.pressed.emit()
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var p:=path("trip"); var old:=path("legacy")
	var cfg:=ConfigFile.new()
	cfg.set_value("road_trip","0",write_slot(1)); cfg.set_value("road_trip","1",write_slot(2,"road_trip",1)); cfg.set_value("off_road","0",write_slot(1,"off_road"))
	cfg.save(old)
	var original:=FileAccess.get_file_as_string(old)
	var a:=Store.new()
	check(a.open(p,old) and not FileAccess.file_exists(p),"legacy read is non-destructive")
	check(a.checkpoint("road_trip",0).stage==1 and a.checkpoint("road_trip",1).stage==2 and a.checkpoint("off_road",0).stage==1,"both trip branches and trail migrate independently")
	check(a.write(write_slot(2)) and a._generation==1,"create verified primary")
	check(a.write(write_slot(2)) and a._generation==1,"identical pause does not re-write flash")
	check(a.write(write_slot(3)) and a._generation==2,"new checkpoint in alternate slot")
	check(FileAccess.get_file_as_string(old)==original,"legacy bytes retained")
	put(p+".tmp",'{"partial":'); put(p+".bak.tmp",'{"version":900}')
	var b:=Store.new()
	check(b.open(p,old) and b.checkpoint("road_trip",0).stage==3,"interrupted writes ignored")
	put(p+".bak","{half")
	check(b.open(p,old) and b.checkpoint("road_trip",0).stage==2 and "recovered" in b.warning,"corrupt newer generation: loaded previous entire dataset")
	check(b.write(write_slot(2)) and b.warning.is_empty() and b._generation==2,"unchanged checkpoint self-heals bad sibling")
	put(p,JSON.stringify({"version":1,"generation":100,"routes":{"road_trip/0":write_slot(1,"off_road")}}))
	check(b.open(p,old) and b.checkpoint("road_trip",0).mode=="road_trip" and b._generation==2,"valid-shaped stamp cannot impersonate another itinerary")
	var tampered:Dictionary=b.checkpoint("road_trip",0)
	tampered.stage=99
	check(b.checkpoint("road_trip",0).stage==2 and not b.write(tampered),"bad progress rejected and returned values detached")
	put(p,"garbage"); put(p+".bak","x".repeat(Store.LIMIT+1))
	check(not b.open(p,old) and not b.write(write_slot(0)) and FileAccess.get_file_as_string(p)=="garbage","two broken slots preserved even if legacy exists")
	put(p,'{"version":2}')
	check(not b.open(p,old) and not b.write(write_slot(0)) and FileAccess.get_file_as_string(p)=='{"version":2}',"newer version locked")
	var badlegacy:=path("legacy2")
	put(badlegacy,'[road_trip]\n0={"v":1,"mode":"off_road","trip":0,"stage":3}')
	var virgin:=path("virgin")
	check(not b.open(virgin,badlegacy) and not b.write(write_slot(0)) and not FileAccess.file_exists(virgin),"mismatched older config kept for recovery")
	var nolegacy:=path("no-old")
	var blocked:=path("blocked"); var c:=Store.new(); c.open(blocked,nolegacy)
	check(c.write(write_slot(1)),"fixture has durable checkpoint")
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(blocked+".bak.tmp"))
	check(not c.write(write_slot(2)) and c.checkpoint("road_trip",0).stage==1,"write failure does not advance memory or lose last valid checkpoint")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(blocked+".bak.tmp"))
	var careerpath:=path("career"); var ledger:=Career.new()
	ledger.load_profile(careerpath); ledger.set_active(true); ledger.pay_service(); ledger.pay_service()
	put(careerpath+".bak","{"); put(careerpath+".tmp","newer partial")
	var reader:=Career.new()
	check(reader.load_profile(careerpath) and reader.services==1 and "Recovered" in reader.save_warning,"career survives truncation and leftover temp")
	reader.set_active(true); reader.pay_service()
	check(reader.services==2 and reader.save_warning.is_empty(),"recovered career writable again")

	var sp:=path("scene"); var prefs:=path("access")
	var s = load("res://pass.tscn").instantiate()
	root.add_child(s); s.set_process(false); s.set_physics_process(false)
	s.accessible.file=prefs
	s.trip_store.open(sp,nolegacy)
	s.menu.access_options.pressed.emit()
	check(s.accessible.dialog.visible,"actual menu opens accessibility settings")
	s.accessible.large_check.button_pressed=true
	check(s.road_hud_text.get_theme_font_size("font_size")==18 and s.walk_hud.get_theme_font_size("font_size")==20,"large type applied to live road and walking prompts")
	var saved_pos:Vector3=s.sim.position; var saved_fuel:float=s.nav.fuel
	s.accessible.steady_check.button_pressed=true
	check(s.camera.get_parent()==s.accessible.anchor and s.sim.position==saved_pos and s.nav.fuel==saved_fuel,"steady chase uses independent visual mount, no physics change")
	s.accessible.dialog.hide()
	choose(s,1,1)
	check(s.driving and s.objectives.trip_id==1,"road trip selected through normal drive menu")
	s.handle(KEY_C); check(s.cockpit and s.camera.get_parent()==s.body,"cockpit remains attached to real vehicle")
	s.sim.roll=.3; s.sim.pitch=.09; s.sim.grade=.05; s.body.rotation=Vector3(.14,s.sim.yaw,-.3)
	s.handle(KEY_C); s.handle(KEY_C)
	s.accessible.update_view()
	check(s.camera.get_parent()==s.accessible.anchor and absf(s.accessible.anchor.rotation.z)<.0001 and absf(s.body.rotation.z)>.20,"chase rejects chassis roll instead of changing it")
	s.objectives.stage=2 # fixture: equivalent to two already-validated stops.
	s.handle(KEY_ESCAPE)
	check(s.trip_store.checkpoint("road_trip",1).stage==2,"pause stores actual scene checkpoint")
	s.objectives.stage=3; s._save_mode()
	s.free()
	put(sp+".bak","{incomplete")
	var next=load("res://pass.tscn").instantiate()
	root.add_child(next); next.set_process(false); next.set_physics_process(false)
	next.accessible.file=prefs; next.accessible.load_preferences()
	check(next.accessible.steady and next.accessible.large,"access settings re-read from local disk")
	next.trip_store.open(sp,nolegacy)
	choose(next,1,1); next._process(1.0/60.0)
	check(next.driving and next.objectives.stage==2 and next.objectives.trip_id==1 and abs(next.Alps.station(next.sim.position)-1600)<.2,"fresh scene returns to last valid Bell itinerary station")
	check("recovered" in next.mode_hud.text,"recovery is communicated in-game")
	next.free()
	for f in paths:
		for suffix in ["",".bak",".tmp",".bak.tmp"]:
			if FileAccess.file_exists(f+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(f+suffix))
	print("M13 QA recovery and access: %d/%d checks"%[checks-failures,checks])
	if failures==0: print("GHATLINE_M13_QA_RECOVERY_PASS")
	quit(int(failures>0))
