extends SceneTree
const Modes=preload("res://m10_objectives.gd")
const Alps=preload("res://alps.gd")
const Ford=preload("res://m7_offroad.gd")
const Motion=preload("res://motion.gd")
var failures:=0
var checks:=0
var car=Motion.new()

func check(yes: bool, label: String) -> void:
	checks+=1
	if yes: print("PASS M10 ",label)
	else:
		failures+=1
		printerr("FAIL M10 ",label)

func update(m, s:float, x:float, v:float, dt:=0.2, foot:=false, flood:=false) -> Dictionary:
	car.position=Alps.point(s,x)
	car.yaw=Alps.heading(s)
	car.speed=v
	Alps.sample(car)
	return m.step(dt,Alps.station(car.position),Alps.offset_at(car.position,s),v,car.surface,Ford.depth_at(s,x),foot,flood)

func road_x(s:float) -> float:
	# Pull into the right-hand forecourt, not a perpendicular teleport.
	return maxf(0,14.0-absf(s-380.0)*0.13)

func drive(m, s0:int, s1:int, trail:=false, rate:=5.0) -> Array:
	var events: Array=[]
	for si in range(s0,s1+1):
		var s:=float(si)
		var x:=Alps.spur(s)-1.7 if trail else road_x(s)
		var result:=update(m,s,x,rate,1.0/rate)
		if not result.is_empty(): events.append(result)
	return events

func wait_at(m, s:float, x:float, v:=0.0, foot:=false, sec:=1.2) -> Array:
	var events: Array=[]
	for i in ceili(sec/0.1):
		var result:=update(m,s,x,v,0.1,foot)
		if not result.is_empty(): events.append(result)
	return events

func run() -> void:
	var m=Modes.new()
	m.start("bad")
	m.start("bad",1)
	check(m.trip_id==0,"non-trip retains one stable reward identity regardless of itinerary selection")
	check(m.mode_id=="free_roam" and m.target_station()<0, "unknown mode defaults to open Free Roam")
	check(update(m,380,15,0).is_empty() and not m.complete(),"open Free Roam never forces objectives or payments")
	for trip in 2:
		m.start("road_trip",trip)
		check(m.trip_id==trip and m.target_station()==0,"trip %d starts at Larch"%trip)
		update(m,0,0,0)
		check(m.target_station()==380 and "petrol" in m.summary(),"next stop and action are readable")
		for i in 12: update(m,380,15,0)
		check(m.stage==0 and m.target_station()==0,"teleporting to stop cannot earn a stamp")
		m.start("road_trip",trip)
		drive(m,0,380)
		check(m.stage==0 and wait_at(m,380,14,2).is_empty(),"must actually stop, not drive through petrol")
		check(wait_at(m,380,14,0,true).is_empty(),"on-foot dwell cannot bank car stop")
		var e:=wait_at(m,380,14)
		check(m.stage==1 and e.size()==1 and e[0].reward==0,"physical petrol forecourt stop stamped once")
		var save:Dictionary=JSON.parse_string(JSON.stringify(m.snapshot()))
		m=Modes.new()
		check(m.restore(save) and m.stage==1 and m.resume_station()==380,"JSON round-trip resumes at last banked trip checkpoint")
		var mid:=1040 if trip==0 else 1600
		var end:=4900 if trip==0 else 5920
		drive(m,380,mid)
		check(m.stage==2,"named bridge/tunnel is a distinct ordered checkpoint")
		drive(m,mid+1,end)
		check(not m.complete() and wait_at(m,end,0,1).is_empty(),"scenic finish requires parked dwell")
		var finish:=wait_at(m,end,0)
		check(finish.size()==1 and finish[0].reward==120 and finish[0].complete and m.complete(),"trip variation can finish and emit its reward")
		check(wait_at(m,end,0).is_empty() and m.target_station()<0,"finished routes do not pay again")
		var done=Modes.new()
		check(done.restore(m.snapshot()) and done.complete() and update(done,end,0,0).is_empty(),"restoring finished trip cannot duplicate payout")
	m.start("off_road")
	update(m,2220,0,0)
	drive(m,2220,2520)
	check(m.stage==0,"main road cannot earn the gravel ascent")
	m.start("off_road")
	var ascent:=drive(m,2220,2520,true)
	check(m.stage==1 and ascent.size()==1,"actual Alpine gravel track earns first gate")
	drive(m,2521,3066,true,10.0)
	check(m.stage==1,"fast water crossing cannot pass")
	m.invalidate_travel()
	update(m,3060,Alps.spur(3060)-1.7,0)
	check(m.stage==1 and m.target_station()==2510,"recovery at ford does not jump to the next stage")
	var sshot:=m.snapshot() as Dictionary
	var trial=Modes.new()
	check(trial.restore(sshot) and trial.resume_station()==2220,"resuming cannot spawn directly inside water")
	drive(trial,2509,3066,true)
	check(trial.stage==2,"genuine shallow low-speed ford traversal passes")
	drive(trial,3067,3670,true)
	check(trial.stage==3,"ridge descent on gravel passes")
	drive(trial,3671,3780,true)
	var finish:=wait_at(trial,3780,Alps.spur(3780)-1.7)
	check(finish.size()==1 and finish[0].reward==180 and trial.complete(),"off-road finish requires a stopped car on gravel")
	m.start("off_road")
	drive(m,2220,2520,true)
	update(m,2520,Alps.spur(2520),0,0.2,false,true)
	check(m.stage==1 and m.target_station()==2510,"flood forces current leg to restart but retains banked stamps")
	var original:Dictionary=m.snapshot()
	for state in [{"v":9,"mode":"road_trip","trip":0,"stage":0},{"v":1,"mode":"off_road","trip":0,"stage":5},{"v":1,"mode":"road_trip","trip":2,"stage":0},{"v":1,"mode":"road_trip","trip":0,"stage":0.5},{"v":1,"mode":"off_road","trip":1,"stage":0},{"v":1,"mode":"cheat","trip":0,"stage":0}]:
		check(not m.restore(state) and m.snapshot()==original,"invalid save rejected atomically: "+str(state))
	m.start("road_trip")
	update(m,0,0,0)
	check(m.step(0.1,NAN,0,0,"Dry",0).is_empty() and m.target_station()==0,"nonfinite stream fails closed")
	print("M10 objectives: %d/%d checks"%[checks-failures,checks])
	if failures==0: print("GHATLINE_M10_OBJECTIVES_PASS")
	quit(0 if failures==0 else 1)

func _initialize() -> void:
	run.call_deferred()
