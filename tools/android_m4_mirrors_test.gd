extends SceneTree
const Mirrors = preload("res://android_m4_mirrors.gd")
var checks := 0
var errors := 0
func ck(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL: "+what)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var road = load("res://pass.tscn").instantiate()
	root.add_child(road)
	road.set_process(false)
	road.set_physics_process(false)
	var touch: Control = road.android_touch
	var pane: Control = touch.get_node_or_null("M4CabinMirrors")
	if pane == null:
		printerr("Missing production Android M4 mirror overlay")
		quit(1)
		return
	var views: Array = road.kit.mirrors.duplicate()
	ck(not pane.showing_cabin() and road.kit.quality == 0,"no costs at boot")
	road.start()
	road.cockpit = true
	ck(pane.showing_cabin(),"driving cockpit")
	touch.m4_actions.page = 2
	for q in [1,2,0]:
		touch.m4_actions.release(touch,"mirrors")
		pane._process(0.016)
		ck(road.kit.quality==q and pane.visible==(q>0),"touch cycles quality %d" % q)
		var boxes := Mirrors.mirror_layout(640,int(q))
		ck(boxes.size()==[0,1,3][q],"correct mirrors in tier")
		for r in boxes:
			ck(not r.intersects(Rect2(14,91,280,99)) and r.end.y<194 and r.position.y>106,"clear of GPS, More button and pedals")
	ck(road.kit.mirrors==views,"no new viewports")
	touch.m4_actions.page = 0
	touch.m4_actions.release(touch,"wiper")
	pane._process(0.016)
	ck(pane.visible and road.kit.wiper==1,"real wiper visible while mirrors off")
	touch.more_open = true
	ck(not pane.showing_cabin(),"hidden behind action sheet")
	touch.more_open = false
	road.cockpit = false
	ck(not pane.showing_cabin(),"hidden on chase camera")
	road.queue_free()
	await process_frame
	await process_frame
	print("Android M4 cockpit mirrors/wipers: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)
