extends SceneTree
const A := preload("res://alps.gd")
const D := preload("res://m11_regions.gd")
const Car := preload("res://motion.gd")
var tested := 0
var failed := 0

func ck(ok: bool, note: String) -> void:
	tested += 1
	if not ok:
		failed += 1
		printerr("FAIL M11 regional road: ",note)

# The actual Kaveri solver is driven by a modest look-ahead controller. It is
# never snapped to road position after launch: steer, throttle, brake and (once)
# a gear shift must move it all the way around both new routes.
func lap(gravel: bool) -> Dictionary:
	var car := Car.new()
	var start := A.point(0.0)
	car.position = Vector3(start.x,0,start.z)
	car.yaw = A.heading(0.0)
	var last := A.station(car.position)
	var progress := 0.0
	var max_err := 0.0
	var samples := 0
	var exit_code := ""
	for i in 115000:
		var s := A.station(car.position)
		progress += wrapf(s-last,-A.LENGTH/2,A.LENGTH/2)
		var d := A.spur(s) if gravel else 0.0
		var error := absf(A.offset_at(car.position,s)-d)
		max_err = maxf(max_err,error)
		if progress>A.LENGTH-1.0 and (s<2 or s>A.LENGTH-1):
			exit_code = "lap"
			break
		if error>3.55 or not car.running or not car.position.is_finite():
			exit_code = "lost"
			break
		var look := s+9.0
		var target := A.point(look,A.spur(look) if gravel else 0.0)-car.position
		var angle := wrapf(atan2(-target.x,-target.z)-car.yaw,-PI,PI)
		var lock := minf(0.54,atan(28.0/maxf(car.speed*car.speed,1.0)))
		if car.speed>9.0 and car.gear==1:
			car.select(2)
		A.sample(car)
		if car.surface=="Gravel": samples+=1
		car.step(1.0/60.0,clampf((13.0-car.speed)*0.7,0,1),clampf((car.speed-14.0)*0.2,0,1),clampf(0.48*angle/lock,-1,1))
		last=s
	return {"outcome":exit_code,"progress":progress,"error_m":max_err,"gravel_ticks":samples}

func _initialize() -> void:
	var val_length := A.route_length(0.0,12000.0)
	ck(A.region_id=="val_sera","default Val Sera")
	ck(not A.set_region("not-a-region") and A.region_id=="val_sera","unknown region leaves active geometry unchanged")
	var val_samples := []
	for s in range(0,12000,100): val_samples.append(A.point(s))
	var summed_main := 0.0
	var summed_spurs := 0.0
	for id in ["lago_bruma","col_vetro"]:
		ck(A.set_region(id),id+" exists")
		var titles := A.region_title()
		ck(not titles.is_empty() and titles!="Val Sera",id+" identity")
		var main_m := A.route_length(0,12000)
		summed_main += main_m
		ck(main_m>7000 and main_m<13500,id+" substantial driveable loop")
		ck(absf(main_m-val_length)>200,id+" not a rescaled POI-only rebrand")
		var err := 0.0
		var off_err := 0.0
		var grade := 0.0
		var cam := Car.new()
		for s in range(0,12000,7):
			var x := -3.0 if (s%2)==0 else 3.0
			var p := A.point(s,x)
			var recovered := A.station(p)
			err = maxf(err,absf(wrapf(recovered-s,-6000,6000)))
			off_err = maxf(off_err,absf(A.offset_at(p,recovered)-x))
			grade = maxf(grade,absf(A.slope(p,A.heading(s))))
		ck(err<0.005 and off_err<0.005,id+" station/offset inverse within 5 mm")
		ck(grade<0.16,id+" grade within 16% envelope")
		ck(A.point(0).distance_to(A.point(12000))<0.01 and absf(angle_difference(A.heading(-1),A.heading(1)))<0.025,id+" loop seam and tangent")
		var alt_length := 0.0
		for span: Vector2 in A.spur_spans():
			ck(A.spur(span.x)==0 and A.spur(span.y)==0 and A.spur(span.x+1)<.002 and A.spur(span.y-1)<.002,id+" smooth gravel joins")
			var mid := (span.x+span.y)*0.5
			var mid_off := A.spur(mid)
			ck(mid_off>58 and absf(angle_difference(A.heading(span.x),A.heading(span.x,true)))<.005,id+" distinct path meets asphalt tangentially")
			alt_length += A.route_length(span.x,span.y,true)
			cam.position=A.point(mid,mid_off); A.sample(cam)
			ck(cam.surface=="Gravel",id+" gravel geometry matches wheel sample")
			cam.position=A.point(mid,mid_off+5); A.sample(cam)
			ck(cam.surface=="Grass",id+" beyond gravel shoulder is grass")
		summed_spurs+=alt_length
		for f: int in A.pump_stations():
			ck(A.forecourt(f) and not A.forecourt(f+42),id+" pump footprint")
		for t: Vector2 in A.tunnel_span_list():
			ck(A.tunnel(t.x+1) and not A.tunnel(t.x-1) and A.weather_exposure(t.x+25,0)==0.0 and A.weather_exposure(t.x+25,7)==1.0,id+" portal/rain agree")
		var run := lap(false)
		ck(run.outcome=="lap" and run.gravel_ticks==0,id+" full paved circuit: "+str(run))
		var alt := lap(true)
		ck(alt.outcome=="lap" and alt.gravel_ticks>500,id+" two gravel alternates in a complete lap: "+str(alt))
		print("M11_REGION ",id," paved_m=",snappedf(main_m,0.1)," extra_gravel_m=",snappedf(alt_length,0.1)," peak_grade_rad=",snappedf(grade,0.001)," dry=",run," mixed=",alt)
	ck(A.set_region("val_sera") and A.route_length(0,12000)==val_length,"original route exact after return")
	for i in val_samples.size(): ck(A.point(i*100)==val_samples[i],"Val Sera anchor unchanged "+str(i))
	print("M11_EXTRA_ROADS paved_m=",snappedf(summed_main,0.1)," gravel_m=",snappedf(summed_spurs,0.1))
	print("M11_REGION_CHECKS ",tested," failed=",failed)
	if failed==0: print("GHATLINE_M11_REGIONS_PASS")
	quit(0 if failed==0 else 1)
