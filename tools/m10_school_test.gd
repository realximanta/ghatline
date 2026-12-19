extends SceneTree
const School = preload("res://m10_school.gd")
const A = preload("res://alps.gd")
var checks := 0
var errors := 0

class Drive:
	var m = School.new()
	var p:Vector3
	var clock := 5.0 # A stable green phase unless a particular crossing is tested.
	var events := 0
	func _init() -> void:
		p=A.point(0,2)
		m.start()
	func tick(pos:Vector3, speed:float, gas:=0.7, brake:=0.0, steer:=0.0, engine:=true, gear:=1, dt:=0.1) -> void:
		if m.step(dt,p,pos,speed,engine,gear,gas,brake,steer,clock):
			events+=1
		p=pos
	func go(s:float,x:float,speed:=5.5,gas:=0.7,brake:=0.0,steer:=0.0,engine:=true,gear:=1) -> void:
		var start_s := A.station(p)
		var start_x := A.offset_at(p,start_s)
		var dst := A.point(s,x)
		var n := maxi(1,ceili(Vector2(dst.x-p.x,dst.z-p.z).length()/0.44))
		for i in range(1,n+1):
			var t:=float(i)/n
			tick(A.point(lerpf(start_s,s,t),lerpf(start_x,x,t)),speed,gas,brake,steer,engine,gear)
	func stay(n:int, speed:=0.0, brake:=0.8) -> void:
		for i in n:
			tick(p,speed,0,brake)
	func lesson1() -> void:
		go(38,2)
		go(44,2,1.0,0.0,0.6)
		stay(7)
	func lesson2() -> void:
		go(Layout.SIGNAL_S,2)
		go(Layout.SIGNAL_S,Layout.SIDE_X,2.0,0.4,0,-0.7)
		go(142.0,Layout.SIDE_X,3.5,0.5,0,0.4)
	func approach() -> void:
		go(Layout.STOP_S+1.0,Layout.SIDE_X)
		go(Layout.STOP_S+1.0,Layout.SIDE_LINE_X+3.0,1.0,0.1,0.4,0.8)
	func cross_stop() -> void:
		go(Layout.STOP_S+1.0,2.4,1.75,0.22,0.0,0.3)
const Layout = preload("res://junction_layout.gd")

func check(ok:bool,desc:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL school: ",desc)

func _initialize() -> void:
	var a := Drive.new()
	check(a.m.lesson==0 and not a.m.failed and a.m.hud_text().contains("15 km/h"),"starts with usable first instruction")
	a.stay(75)
	check(a.m.lesson==0 and not a.m.complete,"idle / elapsed time alone earns nothing")
	a.lesson1()
	check(a.m.lesson==1 and a.m.hud_text().contains("120"),"engine, acceleration, brake and true stop finish lesson one")
	a.lesson2()
	check(a.m.lesson==2 and a.m.hud_text().contains("STOP"),"actual route turn and 8m of side lane finish lesson two")
	a.approach()
	a.stay(9)
	check(a.m.hud_text().contains("Stop complete") and not a.m.complete,"braking in advance earns stop clearance but not graduation")
	a.cross_stop()
	check(a.m.complete and a.events==1 and a.m.lesson==3,"actual crossing then re-entry awards graduation")
	a.tick(a.p,2); a.stay(25)
	check(a.events==1,"award is edge-triggered")
	a.m.start()
	check(a.m.lesson==0 and not a.m.complete and not a.m.failed,"new attempt clears previous progress and diploma state")
	a.p=A.point(0,2); a.lesson1()
	check(a.m.lesson==1,"retry is playable")
	var neutral := Drive.new(); neutral.go(38,2,5.5,0.9,0.0,0.0,true,0); neutral.go(44,2,1.0,0,0.8,0.0,true,0); neutral.stay(15)
	check(neutral.m.lesson==0,"neutral coasting not a valid launch")
	var roll := Drive.new(); roll.go(38,2); roll.go(42,2,1,0,0); roll.stay(18,0,0)
	check(roll.m.lesson==0,"no braking while moving and no braking at rest: lesson not earned")
	var miss := Drive.new(); miss.go(65,2)
	check(miss.m.failed and miss.m.hud_text().contains("practice stop"),"missed brake window fails")
	var cut := Drive.new(); cut.lesson1(); cut.go(95,2); cut.go(95,9)
	check(cut.m.failed,"shortcut across verge rejected")
	var jump := Drive.new(); jump.tick(A.point(141,21),5)
	check(jump.m.failed,"teleport rejected")
	var reset := Drive.new(); reset.go(10,2); reset.p=A.point(0,2); reset.tick(A.point(0.4,2),4)
	check(reset.m.failed,"discontinuous previous sample rejected")
	var red := Drive.new(); red.lesson1(); red.clock=24.0; red.go(115,2)
	check(red.m.failed and red.m.reason.contains("red"),"crossing real red line in controlled lane fails")
	var opposite := Drive.new(); opposite.lesson1(); opposite.go(100,-2); opposite.clock=25; opposite.go(115,-2)
	check(opposite.m.failed and opposite.m.reason.contains("right-hand"),"opposing lane cannot bypass the red-line lesson")
	var fast := Drive.new(); fast.lesson1(); fast.go(75,2); fast.go(89,2,45.0/3.6)
	check(fast.m.failed and fast.m.reason.contains("30"),"posted Larch limit enforced even with no monetary fines")
	var route := Drive.new(); route.lesson1(); route.go(140,2)
	check(route.m.failed and route.m.reason.contains("right turn"),"straight main road cannot satisfy village turn")
	var no_input := Drive.new(); no_input.lesson1(); no_input.go(120,2); no_input.go(120,21); no_input.go(143,21)
	check(no_input.m.failed,"moving sideways with no steering cannot credit the turn")
	var early := Drive.new(); early.lesson1(); early.lesson2(); early.go(255,21); early.stay(24); early.approach(); early.cross_stop()
	check(early.m.failed and early.m.reason.contains("Rolling STOP"),"waiting far back does not clear STOP")
	var slow := Drive.new(); slow.lesson1(); slow.lesson2(); slow.approach(); slow.stay(6); slow.cross_stop()
	check(slow.m.failed and slow.events==0,"near but insufficient actual stop does not pass")
	var wrong := Drive.new(); wrong.lesson1(); wrong.lesson2(); wrong.go(Layout.STOP_S-1.5,21); wrong.go(Layout.STOP_S-1.5,12); wrong.stay(18); wrong.go(Layout.STOP_S-1.5,2.4)
	check(wrong.m.failed,"wrong side of actual STOP crossing cannot count")
	var foot := Drive.new()
	foot.m.step(0.1,foot.p,foot.p,0.0,true,1,0,1,0,0,true)
	check(foot.m.failed,"walking cannot complete driving course")
	var bad:=Drive.new(); bad.m.step(NAN,bad.p,bad.p,0.0,true,1,0,1,0,0)
	check(bad.m.failed,"invalid telemetry rejected")
	print("M10 school: %d/%d checks" % [checks-errors,checks])
	if errors==0:
		print("GHATLINE_M10_SCHOOL_PASS")
	quit(0 if errors==0 else 1)
