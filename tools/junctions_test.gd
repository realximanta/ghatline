extends SceneTree

const A = preload("res://alps.gd")
const L = preload("res://junction_layout.gd")
const J = preload("res://junctions.gd")
const Cell = preload("res://cell.gd")
var errors := 0

func expect(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1
	else:
		print("PASS ",label)

func event(prev: Vector3, now: Vector3, kind: String) -> bool:
	for row in J.player_approaches(prev,now):
		if row.kind==kind and row.crossed:
			return true
	return false

func test_cycle() -> void:
	var safe := true
	var side_green := 0
	var main_green := 0
	var all_red := 0
	for i in 400:
		var t := i*0.1
		var main := J.signal_phase(t)
		var side := J.signal_phase(t,true)
		safe = safe and (main=="red" or side=="red")
		if main=="green":
			main_green+=1
		if side=="green":
			side_green+=1
		if main=="red" and side=="red":
			all_red+=1
	expect(safe and main_green>0 and side_green>0 and all_red>=20,"opposing signal phases interlock")
	expect(J.signal_phase(40.1)==J.signal_phase(0.1),"signal cycle wraps")
	expect(is_inf(J.traffic_control_limit(110,1,false,5.0)),"green permits entry")
	expect(absf(J.traffic_control_limit(100,1,false,26.0)-11.0)<0.01,"ascending red approach")
	expect(absf(J.traffic_control_limit(145,-1,false,26.0)-16.0)<0.01,"descending red approach")
	expect(is_inf(J.traffic_control_limit(140,1,false,26.0)),"line behind ignored")
	expect(is_inf(J.traffic_control_limit(0,1,true,26.0)),"off-spur ignored")
	expect(J.traffic_control_limit(3770,1,true,0,[3865])<21.0,"busy gravel rejoin yields")
	expect(is_inf(J.traffic_control_limit(3770,1,true,0,[3790,100])),"clear gravel rejoin proceeds")
	expect(J.traffic_control_limit(2420,-1,true,0,[2330])<21.0,"opposite spur merges yield too")
	expect(absf(J.traffic_control_limit(3838,1,true,0,[3865])-14.0)<0.01,"late conflict after high advance line yields before merge")
	expect(absf(J.traffic_control_limit(2370,-1,true,0,[2350])-12.0)<0.01,"late conflict after low advance line yields before merge")
	expect(is_inf(J.traffic_control_limit(3859,1,true,0,[3865])),"committed NPC does not stop inside conflict")

func test_crossings() -> void:
	expect(event(A.point(110,2),A.point(112,2),"signal_main"),"correct lane crosses main light")
	expect(not event(A.point(110,-2),A.point(112,-2),"signal_main"),"wrong side cannot trigger main light")
	expect(not event(A.point(112,2),A.point(110,2),"signal_main"),"backing away does not cross")
	expect(not event(A.point(109,21),A.point(113,21),"signal_main"),"parallel side road excluded")
	expect(event(A.point(121.5,10),A.point(121.5,8),"signal_side"),"village exit signal crossing")
	expect(event(A.point(261.5,10),A.point(261.5,8),"stop"),"village exit stop crossing")
	expect(not event(A.point(258,10),A.point(258,8),"stop"),"opposing side-road lane excluded")
	expect(not event(A.point(240,19),A.point(261.5,7),"stop"),"teleports never produce crossings")
	expect(event(A.point(3789,A.spur(3789)+1.5),A.point(3791,A.spur(3791)+1.5),"yield"),"gravel yield crossing")
	expect(not event(A.point(3789,2),A.point(3791,2),"yield"),"through traffic never penalized at spur yield")
	var stationary := false
	for row in J.player_approaches(A.point(261.5,12),A.point(261.5,12)):
		stationary = stationary or (row.kind=="stop" and row.lateral_ok and not row.crossed and row.after>2.9)
	expect(stationary,"stationary driver can establish stop dwell")
	var ok := true
	for sign_data in J.sign_anchors():
		ok = ok and absf(sign_data.direction.length()-1.0)<0.001
		if sign_data.kind=="yield":
			ok = ok and absf(sign_data.lateral)>5.5 and absf(A.spur(sign_data.station)-sign_data.lateral)>3.55
	expect(ok and J.sign_anchors().size()==8,"eight unit-direction sign anchors")

func test_street() -> void:
	var car := preload("res://motion.gd").new()
	var drivable := true
	for s in range(121,261):
		car.position=A.point(s,L.SIDE_X)
		A.sample(car)
		drivable = drivable and car.surface=="Dry"
	for s in [120,260]:
		for x in range(0,24):
			car.position=A.point(s,x)
			A.sample(car)
			drivable=drivable and car.surface=="Dry"
	expect(drivable,"both road mouths connect to a continuous paved side loop")
	car.position=A.point(194,10)
	A.sample(car)
	expect(car.surface=="Grass","island is not misclassified as road")
	var clear := true
	for i in [0,1]:
		var cell := Cell.new()
		cell.build(i)
		for item in cell.solids:
			var s := A.station(item[0])
			var x := A.offset_at(item[0],s)
			if L.blocks(s,x,item[1]+1.0):
				clear = false
	expect(clear,"both streamed cells keep collision proxies off side road")

func _initialize() -> void:
	test_cycle()
	test_crossings()
	test_street()
	print("JUNCTIONS_RESULT ",errors)
	quit(1 if errors else 0)
