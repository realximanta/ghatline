extends SceneTree
## Real fixed-step vehicle + asynchronous world stream. Drive two continuous
## circuits per region, one without any reset between laps. Runtime is
## accelerated simulation, not a 90-minute Windows performance measurement.
const A=preload("res://alps.gd")
const Car=preload("res://motion.gd")
const Stream=preload("res://stream.gd")
var failures:=0
var checks:=0
var travelled:=0.0
var ticks:=0
var joins:=0
func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1; printerr("FAIL M13 soak: ",label)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var stream:=Stream.new()
	root.add_child(stream)
	for id in ["val_sera","lago_bruma","col_vetro"]:
		stream.reset_region()
		A.set_region(id)
		stream.load_at(0,1,true)
		var car:=Car.new()
		car.position=A.point(0); car.position.y=0; car.yaw=A.heading(0)
		var progress:=0.0
		var last:=0.0
		var cell:=0
		var peak_error:=0.0
		var driver_ok:=true
		var covered:=true
		var bounded:=true
		var lap_node_counts:=[]
		for i in 206000:
			var s:=A.station(car.position)
			progress+=wrapf(s-last,-A.LENGTH*.5,A.LENGTH*.5)
			var off:=absf(A.offset_at(car.position,s))
			peak_error=maxf(peak_error,off)
			if off>4.1 or not car.running or not car.position.is_finite():
				driver_ok=false; break
			if progress>=A.LENGTH*(lap_node_counts.size()+1):
				lap_node_counts.append(stream.get_child_count())
				if lap_node_counts.size()==2: break
			var next_cell:=posmod(floori(s/A.CELL),A.COUNT)
			if i%20==0 or next_cell!=cell:
				stream.load_at(s)
				covered=covered and stream.active.has(next_cell)
				bounded=bounded and stream.active.size()<=8 and stream.pending.size()<=2 and stream.last_upload_count<=1 and stream.active.size()==stream.get_child_count()
				if next_cell!=cell:
					joins+=1; cell=next_cell
				# Yield occasionally to service real workers on a single-core runner.
				if i%120==0: await process_frame
			var target:=A.point(s+9.0)-car.position
			var angle:=wrapf(atan2(-target.x,-target.z)-car.yaw,-PI,PI)
			var lock:=minf(.54,atan(28.0/maxf(car.speed*car.speed,1)))
			if car.speed>9.0 and car.gear==1: car.select(2)
			A.sample(car)
			var previous:=car.position
			car.step(1.0/60.0,clampf((13-car.speed)*.7,0,1),clampf((car.speed-14)*.2,0,1),clampf(.48*angle/lock,-1,1))
			stream.constrain(car,s)
			travelled+=previous.distance_to(car.position); ticks+=1; last=s
		check(driver_ok and lap_node_counts.size()==2,id+" drives both full laps without a reset")
		check(covered,id+" never outruns available cell")
		check(bounded,id+" no accumulated nodes or pending jobs")
		check(lap_node_counts.size()==2 and abs(int(lap_node_counts.back())-int(lap_node_counts.front()))<=1,id+" live stream node budget stable after second loop")
		print("M13_SOAK_REGION ",id," laps=",lap_node_counts.size()," peak_road_error_m=",snappedf(peak_error,.01)," end_nodes=",lap_node_counts)
		# Leave jobs pending at dismissal as a stress case for the join barrier.
		stream.load_at(A.LENGTH*.5,-1); stream.reset_region()
		check(stream.get_child_count()==0 and stream.active.is_empty() and stream.pending.is_empty(),id+" teardown releases cells and joins builders")
	A.set_region("val_sera"); stream.free()
	check(joins>=350 and travelled>55000,"all regions, >55 km and >=350 streamed boundaries")
	print("M13_SOAK totals km=",snappedf(travelled/1000,.01)," simulated_minutes=",snappedf(ticks/3600.0,.01)," boundaries=",joins," checks=",checks," failures=",failures)
	if failures==0: print("GHATLINE_M13_QA_SOAK_PASS")
	quit(int(failures>0))
