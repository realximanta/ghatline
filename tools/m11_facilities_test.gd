extends SceneTree
const A = preload("res://alps.gd")
const Facilities = preload("res://m11_facilities.gd")
const Nav = preload("res://navigator.gd")
const Cell = preload("res://cell.gd")
const Car = preload("res://motion.gd")
var count:=0
var failures:=0

func check(yes:bool,what:String)->void:
	count+=1
	if not yes:
		failures+=1; push_error(what)

func _initialize()->void:
	_run.call_deferred()

func _run()->void:
	var nav=Nav.new()
	root.add_child(nav)
	var sim=Car.new()
	var original_facilities_count:=0
	for id:String in ["val_sera","lago_bruma","col_vetro"]:
		A.set_region(id)
		nav.refresh_region()
		check(nav.region==id and nav.selected==-1 and nav.pois.size()>=8,id+" recreated its map and cleared previous pins")
		var mid:=A.point(0)
		check(nav.project(mid).distance_to(Vector2(A.radius(0),0))<0.01,id+" local projection")
		check(nav.points.size()==1201 and nav.branches.size()==A.spur_spans().size(),id+" all distinct routes drawn")
		check(absf(nav.metres.back()-A.route_length(0,A.LENGTH))<2.0,id+" displayed distance matches 1m sampled route")
		if id=="val_sera": original_facilities_count=nav.pois.size()
		else:
			check(nav.pois.size()==8 and nav.pois.size()!=original_facilities_count,id+" independent catalog")
			check(nav.metres.back()>7000 and nav.metres.back()<12000,id+" measured road length is not the old 13.2 km")
		check(Facilities.pumps_for(id)==A.pump_stations(),id+" geometry and gameplay use the same pump stations")
		for pump in A.pump_stations():
			sim.position=A.point(pump,10.5); sim.yaw=A.heading(pump); sim.speed=0.0; sim.running=false
			nav.fuel=3.0; nav.update(sim,1.0,true)
			check(nav.near_pump and is_equal_approx(nav.fuel,6.0),id+" stopped motor may refuel")
			sim.running=true; nav.update(sim,1.0,true)
			check(nav.fuel<6 and nav.fuel>5.9,id+" engine-on fuel consumption cannot refill"); sim.running=false
			check(nav.on_foot_pump(A.point(pump,12),sim.position),id+" pedestrian next to parked car reaches pump")
			check(not nav.on_foot_pump(A.point(pump,22),sim.position),id+" distant pedestrian cannot fill car")
			check(not nav.on_foot_pump(A.point(pump+200,12),sim.position),id+" unrelated stop cannot operate car")
			for x in [7.0,24.01,0.0]:
				var prior:float=nav.fuel; sim.position=A.point(pump,x); nav.update(sim,1.0,true)
				check(not nav.near_pump and nav.fuel==prior,id+" lane/off-shoulder no free refill")
			sim.position=A.point(pump,10.5); sim.speed=0.5; var prior:float=nav.fuel; nav.update(sim,1.0,true)
			check(nav.fuel==prior,id+" moving car cannot refuel"); sim.speed=0.0
			check(Facilities.pump_index(id,pump,8.0,true)>=0 and Facilities.pump_index(id,pump,8.0)==-1,id+" walking/vehicle forecourt edge rules")
		nav.cycle_target(-1); check(nav.selected==nav.pois.size()-1,id+" previous from Auto wraps")
		nav.cycle_target(1); check(nav.selected==-1,id+" next from last back to Auto")
		if id=="val_sera": continue
		for idx in nav.pois.size():
			var f:Array=nav.pois[idx]
			var s:=float(f[2]); var offset:=Facilities.spur_x(f)
			var here:Dictionary=nav.path_to(s,offset,f)
			check(absf(float(here.metres))<0.05,id+" same road at destination "+str(f[1]))
			if str(f[3]) in ["fuel","rest","lookout"]:
				var cell=Cell.new()
				Facilities.append_cell(cell,id,floori(s/200))
				check(cell.boxes.size()>=3 and cell.solids.size()>=2,id+" visible and solid facility "+str(f[1]))
				check(Facilities.reserved(id,s,offset+11,1) and not Facilities.reserved(id,s,offset-11,1),id+" scenery clear on selected side")
				var ok:=true
				for proxy in cell.solids:
					if A.point(s,offset+10.5).distance_to(proxy[0]) < float(proxy[1])+1.5:
						ok=false
				check(ok,id+" turnout and exit are unobstructed")
			if bool(f[4]):
				check(not A.tunnel(s) and not A.bridge(s),id+" turnout not in tunnel or on bridge")
				var across:Dictionary=nav.path_to(s,0.0,f)
				check(float(across.metres)>400 and float(across.metres)<3500,id+" cannot teleport from asphalt to parallel gravel pin")
				check(across.cue=="Take gravel fork",id+" result includes turn guidance")
				var near_gravel:Dictionary=nav.path_to(s-25,A.spur(s-25),f)
				check(float(near_gravel.metres)>7.0 and float(near_gravel.metres)<80.0 and near_gravel.direction==1,id+" direct branch approach")
				nav.selected=-1; sim.yaw=A.heading(s-20)
				sim.position=A.point(s-20,0); nav.update(sim,1.0,false)
				check(nav.destination!=idx,id+" automatic navigation does not promise parallel gravel lookout on asphalt")
				sim.position=A.point(s-20,A.spur(s-20)); sim.yaw=A.heading(s-20,true); nav.update(sim,1.0,false)
				check(nav.destination==idx and nav.distance<60,id+" automatic navigation reaches lookout along gravel road")
				nav.selected=idx
				sim.position=A.point(s,offset); sim.yaw=A.heading(s,true); nav.update(sim,1.0,false)
				check(nav.guidance!="Arrived",id+" rolling past in the gravel lane is not an arrival on the pad")
				sim.position=A.point(s,offset+9.5); nav.update(sim,1.0,false)
				check(nav.guidance=="Arrived",id+" actual turnout arrival in live navigation")
		var first:Array=nav.pois[0]
		var seam:Dictionary=nav.path_to(11999.0,0.0,first)
		check(seam.direction==1 and seam.metres<300,id+" route follows ring seam")
		var far_pump:=380.0 if id=="lago_bruma" else 760.0
		sim.position=A.point(far_pump,10.5); nav.update(sim,0.1,true)
		check(not nav.near_pump,id+" never resurrects another region's pump")
		check(nav.on_foot_pump(A.point(6900 if id=="lago_bruma" else 6880,10.5),A.point(6900 if id=="lago_bruma" else 6880,10.5)),id+" second forecourt active")
	A.set_region("val_sera"); nav.refresh_region()
	check(nav.selected==-1 and nav.pois[0][1]=="Larch village","returning to Val restores original landmark order")
	nav.free()
	print("M11 facility/navigation: %d/%d checks"%[count-failures,count])
	if failures==0: print("GHATLINE_M11_FACILITIES_PASS")
	quit(int(failures>0))
