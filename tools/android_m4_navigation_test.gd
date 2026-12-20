extends SceneTree
const Guide := preload("res://android_m4_navigation.gd")
var passed := 0
var issues := 0

func ck(ok: bool, msg: String) -> void:
	if ok: passed += 1
	else:
		issues += 1
		push_error(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1040,468)
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	var touch: Control = road.android_touch
	if touch==null or not road.android_m4_enabled():
		push_error("Use -- --android-m4"); quit(1); return
	var guide = touch.get_node_or_null("MobileNavigation")
	if guide==null:
		guide=Guide.new();guide.name="MobileNavigation"
		guide.setup(road,touch);touch.add_child(guide)
	road.start()
	road.set_physics_process(false)
	road.place(89,false)
	road.nav.update(road.sim,.25,false)
	guide._process(.25)
	var n=road.nav
	ck(guide.visible,"Guide hidden during driving")
	ck(guide.mouse_filter==Control.MOUSE_FILTER_IGNORE and guide.focus_mode==Control.FOCUS_NONE,"Guide intercepts input")
	ck(guide.info.target==n.pois[n.destination][1] and guide.info.distance>=0,"Auto POI/distance from live nav")
	ck(guide.info.region=="Val Sera","Val Sera region identity")
	ck(Guide.compass(PI/2)=="W" and Guide.compass(0)=="N" and Guide.compass(-PI/2)=="E","Heading aligns with Godot axes")
	ck(Guide.metres(0.)=="0 m" and Guide.metres(1500.)=="1.5 km","Metric units")
	touch.m4_actions.page=2
	touch.m4_actions.release(touch,"gps_next")
	road.nav.update(road.sim,.25,false);guide.sync()
	ck(n.selected==0 and guide.info.selected and guide.info.target==n.pois[n.selected][1],"Destination button")
	ck(guide.info.cue==n.guidance and not n.guidance.is_empty(),"Uses route graph junction guidance")
	var src: Dictionary = n.path_to(n.station,road.Alps.offset_at(road.sim.position,n.station),n.pois[n.selected])
	ck(is_equal_approx(guide.info.distance,src.metres),"Road distance not straight-line distance")
	touch.m4_actions.release(touch,"gps")
	guide.sync()
	ck(guide.info.mode==1 and n.points.size()>1000 and guide.bounds.has_area(),"Map mode uses cached Windows route")
	var cache:int=guide.map_fits
	for i in 10: guide.sync()
	ck(cache==guide.map_fits,"Map fit recomputed on static region")
	for w: float in [520.,640.,800.]:
		touch.size=Vector2(w,360)
		for view in 3:
			var rect:=Guide.panel_rect(w,360,view,true)
			var valid:=Rect2(0,0,w,360).encloses(rect)
			for r: Rect2 in touch.layout().values():
				valid=valid and not rect.intersects(r)
			ck(valid,"Guidance overlaps controls at %f view %d"%[w,view])
	touch.more_open=true;guide._process(.25);ck(not guide.visible,"HUD behind control panel")
	touch.more_open=false
	touch.m4_actions.release(touch,"gps")
	guide._process(.25);ck(not guide.visible and n.mode==2,"Hidden free roam GPS still draws")
	road.handle(KEY_ESCAPE)
	ck(road.select_region("lago_bruma"),"Select Lago Bruma")
	road.start();road.nav.update(road.sim,.25,false);guide.sync()
	ck(guide.info.region=="Lago Bruma" and guide.map_fits==cache+1,"Stale region bounds or label")
	road.handle(KEY_ESCAPE);road.select_region("val_sera")
	road.menu.mode_select.select(1);road.start();road.nav.mode=2;guide._process(.25)
	ck(guide.visible and guide.info.objective==road.objectives.summary(),"Road Trip objective lost with GPS closed")
	road.mode_id="driving_school";guide.sync()
	ck(str(guide.info.objective).begins_with("School"),"School objective missing")
	road.mode_id="career";guide.sync()
	ck(str(guide.info.objective).contains("parcel"),"Career delivery missing")
	road.walker.on_foot=true;guide._process(.25);ck(not guide.visible,"Guide visible while walking")
	road.queue_free();await process_frame;await process_frame
	print("GHATLINE_ANDROID_M4_NAV_OK %d checks, %d failures"%[passed,issues])
	quit(0 if issues==0 else 1)
