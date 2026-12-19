extends SceneTree
const Career=preload("res://m10_career.gd")
const Alps=preload("res://alps.gd")
const Passenger=preload("res://m8_passengers.gd")
const Rules=preload("res://enforcement.gd")
class TankAndTrip:
	extends RefCounted
	var tank_capacity:=35.0
	var fuel:=7.0
	var odometer:=1250.0
var count:=0
var failed:=0
var fixtures:Array[String]=[]
func check(v:bool, name:String) -> void:
	count+=1
	if not v:
		printerr("FAIL M10 career ",name); failed+=1
func _file(kind:String)->String:
	var p:="user://test-m10-%s-%s-%s.json"%[kind,OS.get_process_id(),Time.get_ticks_usec()]
	fixtures.append(p)
	return p
func put(p:String,s:String):
	var f:=FileAccess.open(p,FileAccess.WRITE)
	f.store_string(s); f.close()
func job(s, depart:float, arrive:float):
	# Follow real ribbon over the pass, then stop near the depot.
	s.record_drive(0.1,0,depart,Alps.point(depart),true)
	var distance:=absf(arrive-depart)
	var steps:=ceili(distance/0.5)
	var p:=Alps.point(depart)
	for i in range(1,steps+1):
		var station:=lerpf(depart,arrive,float(i)/steps)
		var now:=Alps.point(station)
		s.record_drive(0.1,now.distance_to(p)/0.1,station,now,true)
		p=now
	s.record_drive(0.1,0,arrive,p,true)

func _initialize():
	_run.call_deferred()
func _run():
	var path:=_file("profile")
	var c:=Career.new()
	check(c.load_profile(path),"absent profile starts offline")
	check(c.credits()==100.0 and c.generation==0,"100 initial credits; no save minted just by a read")
	check(c.can_drive("satpura") and not c.can_drive("bogus"),"free roam has all real vehicles")
	for i in 10: c.observe_fines(40)
	check(c.pay_service() and is_equal_approx(c.buy_fuel(1),1) and c.credits()==100.0 and not FileAccess.file_exists(path),"no expenses or forced save in Free Roam")
	c.set_active(true,40)
	check(c.can_drive("kaveri") and not c.can_drive("nilgiri"),"one owned starter")
	check(not c.purchase_vehicle("nilgiri") and c.credits()==100.0 and not c.purchase_vehicle("unknown"),"can't purchase without enough earned credits")
	var rules:=Rules.new()
	c.set_active(true,rules.total_fines)
	for i in 330: rules.step(1.0/60.0,80.0,50.0,[],float(i)/60.0,Callable(),{})
	c.observe_fines(rules.total_fines)
	var fined:=c.wallet
	for i in 40: c.observe_fines(rules.total_fines)
	check(rules.violation_count==1 and c.total_fine_units==rules.total_fines*1000,"real M5 sustained speeding yields one career debit")
	check(c.wallet==fined and fined<0,"negative balance remains a visible tab")
	c.observe_fines(0); c.observe_fines(5)
	check(c.wallet==fined-5000,"reset enforcement totals do not refund or double-charge")
	check(c.pay_service() and c.services==1 and c.wallet==fined-20000,"essential service still available on tab")
	var before:=c.wallet
	for i in 60: c.buy_fuel(0.05)
	check(c.wallet==before-6000 and c.fuel_paid_units==6000,"actual 3 L billed 6 cr, not 60 rounded transactions")
	var f_before:=c.fuel_paid_units
	check(c.buy_fuel(-3)==0 and c.buy_fuel(INF)==0 and c.fuel_paid_units==f_before,"reject impossible fuel")
	c.tick(1); c.tick(1); c.tick(1)
	var resumed:=Career.new(); check(resumed.load_profile(path),"reload autosaved fuel")
	check(resumed.wallet==c.wallet and resumed.services==1 and resumed.total_fine_units==c.total_fine_units,"costs persist after new instance")
	check(c.record_completion("driving_school") and not c.record_completion("driving_school") and not c.record_completion("fake"),"first school clear recorded once; no fake objectives")
	# Actual passenger controller verifies board and destination before emitting signals.
	var riders:=Passenger.new()
	riders.boarded.connect(c.boarded); riders.alighted.connect(c.alighted)
	var pickup:Vector3=Passenger.stop_position(0)
	var dest:Vector3=Passenger.stop_position(1)
	before=c.wallet
	riders.interact(true,pickup,pickup,0)
	check(c.wallet==before,"no advance fare on boarding")
	riders.interact(true,dest,dest,0)
	check(c.wallet==before+60000 and c.rides.has("mira"),"real passenger trip pays once")
	c.alighted("mira","larch_petrol"); c.boarded("mira","larch"); c.alighted("mira","larch_petrol")
	check(c.wallet==before+60000,"replaying passenger signals can't farm fares")
	c.alighted("luca","pine_petrol")
	check(not c.rides.has("luca"),"unmatched dropoff cannot pay")
	riders.free()
	var bpath:=_file("courier"); var courier:=Career.new(); courier.load_profile(bpath); courier.set_active(true)
	courier.record_drive(.1,0,120,Alps.point(120,60),true)
	check("Collect" in courier.summary(),"matching station far from road cannot pick up")
	courier.record_drive(.1,0,120,Alps.point(120),true); courier.record_drive(.1,0,120,Alps.point(120),true)
	check("Deliver" in courier.summary(),"parcel physically collected")
	courier.record_drive(.1,0,380,Alps.point(380),true)
	check(courier.jobs==0 and "Collect" in courier.summary(),"teleport cannot finish job")
	courier.record_drive(.1,0,120,Alps.point(120),true); courier.record_drive(.1,0,120,Alps.point(120),true)
	courier.interrupt_trip(); check("Collect" in courier.summary(),"reset cancels parcel")
	job(courier,120,380)
	check(courier.jobs==1 and courier.credits()==170 and "Larch petrol" in courier.summary(),"complete actual Larch delivery; next pickup changes")
	job(courier,380,1040)
	check(courier.jobs==2 and courier.credits()==270,"second, longer courier job pays distinct rate")
	check(courier.price("konkan")==200 and courier.purchase_vehicle("konkan") and courier.credits()==70.0,"earned touring hatch purchase")
	check(courier.purchase_vehicle("konkan") and courier.credits()==70.0 and courier.can_drive("konkan"),"already owned never charged twice")
	var re:=Career.new(); check(re.load_profile(bpath),"load latest intact generation")
	re.set_active(true)
	check(re.jobs==2 and re.credits()==70 and re.can_drive("konkan") and not re.can_drive("satpura"),"ownership and contract index survive restart")
	var tank:=TankAndTrip.new()
	var motor:=preload("res://m7_powertrain.gd").new()
	var tyres:=preload("res://m7_tyres.gd").new()
	var ford:=preload("res://m7_offroad.gd").new()
	check(re.restore_vehicle("kaveri",motor,tyres,ford,tank,tank) and tank.fuel==21.0 and tank.odometer==0.0,"new owned car uses stock condition, not previous Free Roam fuel")
	motor.consume_start(); motor.wear=.35; motor.oil_condition=.62; motor.coolant_c=97.0
	tyres.impact(1,14.0); tyres.tick(3.0,17.0,"Gravel",[.4,.5,.6,.4],26.0)
	ford.flooded=true; ford.dry_remaining=15.0; ford.traction_assist=true
	var air:float=tyres._air[1]
	var damage:float=tyres.body_damage
	var charge:float=motor.battery_soc
	check(re.park_vehicle("kaveri",motor,tyres,ford,6.25,3741.5) and re.save_now(),"actual mechanical and tyre models fit validated v1 garage snapshot")
	check(not re.park_vehicle("satpura",motor,tyres,ford,6.25,3741.5),"cannot persist an unowned garage vehicle")
	var real_reload:=Career.new(); check(real_reload.load_profile(bpath),"valid garage survives restart")
	real_reload.set_active(true)
	tyres.repair(); motor.service(); ford.recover(); tank.fuel=35.0; tank.odometer=0
	check(real_reload.restore_vehicle("kaveri",motor,tyres,ford,tank,tank),"restore active car after relaunch")
	check(tank.fuel==6.25 and tank.odometer==3741.5 and motor.wear==.35 and motor.battery_soc==charge and motor.oil_condition==.62,"fuel, mileage, wear, oil and charge restored")
	check(tyres.punctured[1] and is_equal_approx(tyres._air[1],air) and is_equal_approx(tyres.body_damage,damage) and ford.flooded and ford.dry_remaining==15,"puncture/air/impact and flooded-engine state restored")
	check(not real_reload.park_vehicle("kaveri",motor,tyres,ford,INF,1000),"bad state cannot contaminate last valid snapshot")
	# Add another valid generation before the deliberate overwrite below.
	real_reload.pay_service()
	re=real_reload
	var primary:=re._last_slot
	put(primary,'{"version":1')
	var restored:=Career.new()
	check(restored.load_profile(bpath) and "Recovered" in restored.save_warning and restored.jobs>0,"damaged latest slot recovers earlier valid generation")
	check(not restored.can_drive("invalid") and restored.save_now(),"valid recovered generation usable")
	put(bpath,'{"version":91}')
	var future:=Career.new(); check(not future.load_profile(bpath),"unknown future version never downgraded")
	future.set_active(true); future.pay_service()
	check(not future.save_now() and FileAccess.get_file_as_string(bpath)=='{"version":91}',"newer data preserved after attempted expense")
	var bad:=_file("bad"); put(bad,'{"version":1,"wallet":9999999999999999}'); put(bad+".bak","junk")
	var invalid:=Career.new()
	check(not invalid.load_profile(bad) and "preserved" in invalid.save_warning,"two broken slots remain intact")
	check(not invalid.save_now() and FileAccess.get_file_as_string(bad+".bak")=="junk","unreadable slots never overwritten without action")
	var empty:=Career.new(); check(not empty.load_profile(_file("missing")+"/missing/slot") or not empty.save_now(),"unwritable path fails visibly")
	c.set_active(false,c.total_fine_units/1000); before=c.wallet
	c.pay_service(); c.observe_fines(90000); c.alighted("luca","pine_petrol"); c.buy_fuel(2)
	check(c.wallet==before and c.can_drive("satpura"),"leaving Career restores free play without spending")
	for f in fixtures:
		for suffix in ["",".bak",".tmp",".bak.tmp"]:
			if FileAccess.file_exists(f+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(f+suffix))
	print("M10 career: %d/%d checks"%[count-failed,count])
	if failed==0: print("GHATLINE_M10_CAREER_PASS")
	quit(1 if failed else 0)
