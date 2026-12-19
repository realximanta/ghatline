extends Control
const A = preload("res://alps.gd")
const Facilities = preload("res://m11_facilities.gd")
var mode := 0
var scene
var fuel := 21.0
var tank_capacity := 35.0
var direction := 1
var points := PackedVector2Array()
var branch := PackedVector2Array() # First gravel trace retained for older tooling.
var branches := []
var spans: Array[Vector2] = []
var metres: Array[float] = []
var gravel_metres: Array[float] = []
var station := 0.0
var near_pump := false
var destination := 0
var distance := 0.0
var pois := []
var region := ""
var selected := -1
var guidance := ""
var map_scale := 0.086
var _refresh_after := 0.0
var _last_stage := -99.0
const INK := Color("10252bf2")
const MINT := Color("a9f4bc")
const AMBER := Color("ffbc59")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh_region()

func refresh_region() -> void:
	if region==A.region_id:
		return
	region=A.region_id
	selected=-1
	station=0
	destination=0
	direction=1
	near_pump=false
	guidance=""
	distance=0
	_refresh_after=0
	_last_stage=-99.0
	pois=Facilities.catalog(region)
	points.clear()
	branch.clear()
	branches.clear()
	metres.assign([0.0])
	gravel_metres.assign([0.0])
	spans.assign(A.spur_spans())
	for _span in spans:
		branches.append(PackedVector2Array())
	var previous:=A.point(0); var last_gravel:=previous
	var max_radius:=1.0
	for s in range(0,12001,10):
		var pos:=A.point(s); var gravel:=A.point(s,A.spur(s))
		points.append(project(pos))
		var uv:=project(gravel); max_radius=maxf(max_radius,maxf(absf(uv.x),absf(uv.y)))
		for k in spans.size():
			var interval:Vector2=spans[k]
			if s>=interval.x and s<=interval.y:
				branches[k].append(uv)
		if s>0:
			metres.append(metres.back()+pos.distance_to(previous))
			gravel_metres.append(gravel_metres.back()+gravel.distance_to(last_gravel))
		previous=pos; last_gravel=gravel
	if not branches.is_empty():
		branch=branches[0]
	map_scale=.086 if region=="val_sera" else 174.0/max_radius

func project(p:Vector3)->Vector2:
	var c:=A.center()
	return Vector2(p.x-c.x,p.z-c.z)

func cycle_target(delta:int) -> void:
	refresh_region()
	if pois.is_empty() or delta==0: return
	selected=posmod(selected+1+signi(delta),pois.size()+1)-1
	_refresh_after=0.0
	queue_redraw()

func on_foot_pump(person:Vector3,car:Vector3)->bool:
	var s:=A.station(person); var cs:=A.station(car)
	var j:=Facilities.pump_index(A.region_id,s,A.offset_at(person,s),true)
	if j<0 or j!=Facilities.pump_index(A.region_id,cs,A.offset_at(car,cs)):
		return false
	return Vector2(person.x-car.x,person.z-car.z).length_squared()<=25.0

func metre_at(s:float,gravel:=false)->float:
	var list:=gravel_metres if gravel else metres
	var j:=clampi(floori(s/10),0,1199)
	return lerpf(list[j],list[j+1],clampf(s/10-j,0.0,1.0))

func branch_at(s:float)->int:
	for j in spans.size():
		var span:Vector2=spans[j]
		if s>span.x and s<span.y: return j
	return -1

func _link(adj:Array,a:int,b:int,cost:float,sign_:int,route:int)->void:
	adj[a].append([b,cost,sign_,route])
	adj[b].append([a,cost,-sign_,route])

## Tiny graph: two end portals per gravel ribbon, plus vehicle and destination.
## A pin on a parallel road is reachable only at an actual fork. Edges store
## sampled 3D distances, never line-of-sight distance through the mountain.
func path_to(s:float,x:float,target:Array)->Dictionary:
	var ss:=fposmod(s,A.LENGTH)
	var positions: Array[float] = []
	var main_nodes: Array[int] = []
	var tracks := []
	for j in spans.size():
		var interval:Vector2=spans[j]
		var i:=positions.size()
		positions.append(interval.x); positions.append(interval.y)
		main_nodes.append(i); main_nodes.append(i+1)
		tracks.append([i,i+1])
	var start:=positions.size(); var end:=start+1
	var active:=branch_at(ss)
	var bx:=A.spur(ss)
	if bx<2 or absf(x-bx)>=absf(x): active=-1
	var finish:=branch_at(float(target[2])) if bool(target[4]) else -1
	positions.append(ss); positions.append(float(target[2]))
	if active<0: main_nodes.append(start)
	else: tracks[active].append(start)
	if finish<0: main_nodes.append(end)
	else: tracks[finish].append(end)
	var adj:=[]; var dist:=[]; var via:=[]; var done:={}
	for _n in positions.size():
		adj.append([]); dist.append(INF); via.append([])
	main_nodes.sort_custom(func(a:int,b:int): return positions[a]<positions[b] if positions[a]!=positions[b] else a<b)
	for j in main_nodes.size():
		var n1:=main_nodes[j]; var n2:=main_nodes[(j+1)%main_nodes.size()]
		var cost:=metre_at(positions[n2])-metre_at(positions[n1])
		if j==main_nodes.size()-1: cost+=metres.back()
		_link(adj,n1,n2,cost,1,-1)
	for j in tracks.size():
		var list:Array=tracks[j]
		list.sort_custom(func(a:int,b:int):return positions[a]<positions[b] if positions[a]!=positions[b] else a<b)
		for k in list.size()-1:
			var n1:int=list[k];var n2:int=list[k+1]
			_link(adj,n1,n2,metre_at(positions[n2],true)-metre_at(positions[n1],true),1,j)
	dist[start]=0.0
	for _n in positions.size():
		var who:=-1; var best:=INF
		for j in positions.size():
			if not done.has(j) and dist[j]<best: best=dist[j];who=j
		if who<0 or who==end: break
		done[who]=true
		for edge in adj[who]:
			var next:int=edge[0]; var cost:float=dist[who]+edge[1]
			if cost+0.00001<dist[next]:
				dist[next]=cost; via[next]=[who,edge[2],edge[3]]
	var legs:=[]; var k:=end
	while k!=start and not via[k].is_empty():
		var prev:Array=via[k]; legs.push_front([prev[1],prev[2],positions[k]])
		k=int(prev[0])
	var bearing:=direction
	var turn:="Stay on main road"
	if not legs.is_empty():
		bearing=int(legs[0][0])
		var route:int=legs[0][1]
		turn="Follow gravel" if route>=0 else "Stay on main road"
		for j in range(1,legs.size()):
			if legs[j][1]!=route:
				turn="Rejoin main road" if route>=0 else "Take gravel fork"
				break
	return {"metres":float(dist[end]),"direction":bearing,"cue":turn}

func update(sim,dt:float,fill:bool)->void:
	refresh_region()
	station=A.station(sim.position)
	var alignment:=cos(sim.yaw-A.heading(station))
	if absf(alignment)>0.2: direction=1 if alignment>0 else -1
	var x:=A.offset_at(sim.position,station)
	near_pump=Facilities.pump_index(region,station,x)>=0
	if sim.running:
		fuel=maxf(0,fuel-dt*(0.72+sim.throttle*sim.rpm*0.0024)/3600)
		if fuel<=0: sim.running=false
	elif near_pump and absf(sim.speed)<0.1 and fill:
		fuel=minf(tank_capacity,fuel+dt*3)
	if selected<0:
		var best:=A.LENGTH
		var active:=-1
		if region!="val_sera" and A.spur(station)>2.0 and absf(x-A.spur(station))<absf(x):
			active=branch_at(station)
		for i in pois.size():
			var target_s:=float(pois[i][2]); var on_branch:=bool(pois[i][4])
			if region!="val_sera":
				# Auto follows the road under the wheels. Cross-road destinations
				# are still selectable, but never "up next" through a mountain.
				if on_branch and (active<0 or active!=branch_at(target_s) or (target_s-station)*direction<0): continue
				if not on_branch and active>=0 and branch_at(target_s)==active: continue
			var gap:=fposmod((target_s-station)*direction,A.LENGTH)
			if gap<best: best=gap;destination=i
		var ds:=float(pois[destination][2])
		distance=fposmod((metre_at(ds)-metre_at(station))*direction,metres.back())
		if active>=0:
			if bool(pois[destination][4]):
				distance=absf(metre_at(ds,true)-metre_at(station,true))
			else:
				var join:=spans[active].y if direction>0 else spans[active].x
				distance=absf(metre_at(join,true)-metre_at(station,true))+fposmod((metre_at(ds)-metre_at(join))*direction,metres.back())
		guidance=""
		return
	destination=selected
	_refresh_after-=dt
	if _refresh_after<=0 or absf(station-_last_stage)>45:
		_refresh_after=0.20; _last_stage=station
		var target:Array=pois[selected]
		var p:=path_to(station,x,target)
		distance=p.metres
		var lateral:=x-Facilities.spur_x(target)
		var in_zone:=absf(lateral)<23.0
		if target[3]=="fuel": in_zone=near_pump
		elif target[3] in ["lookout","rest"]: in_zone=lateral>=4.5 and lateral<=21.5
		var arrived:bool=distance<18.0 and in_zone
		guidance="Arrived" if arrived else ("Turn around when safe" if int(p.direction)!=direction else str(p.cue))
		if target[3]=="fuel" and distance<35 and not near_pump:
			guidance="Enter signed forecourt"

func label(p:Vector2,txt:String,color:=Color.WHITE,px:=13)->void:
	draw_string(ThemeDB.fallback_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw()->void:
	if mode==2 or not scene or not is_instance_valid(scene) or pois.is_empty():
		return
	var sim=scene.sim; var focus:=Vector2(751,96)
	if mode==1:
		draw_rect(Rect2(177,14,500,452),INK)
		focus=Vector2(427,238)
		# Transform the drawing context, not 1,201+ points into a newly
		# allocated packed array each rendered frame. Width stays 3 screen px.
		draw_set_transform(focus,0.0,Vector2.ONE*map_scale)
		draw_polyline(points,MINT,3.0/map_scale,true)
		for ribbon in branches:
			if ribbon.size()>1: draw_polyline(ribbon,AMBER,3.0/map_scale,true)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		# Each pin is anchored to its actual main or gravel carriageway.
		for i in pois.size():
			var row:Array=pois[i]
			var p:=focus+project(A.point(float(row[2]),Facilities.spur_x(row)))*map_scale
			draw_circle(p,6.5 if i==selected else 3.5,Color.WHITE if i==selected else AMBER)
			if region=="val_sera" and i in [1,2,3,6,7,8,10,12]:
				label(p+Vector2(-35,-8),str(row[1]),Color.WHITE,12)
			elif region!="val_sera":
				label(p+Vector2(-19,-7),str(row[1]),Color.WHITE,12)
		label(Vector2(198,41),"%s   /   %.1f km"%[A.region_title().to_upper(),metres.back()/1000.0],MINT,16)
		label(Vector2(196,433),"[ / ]  Destination: "+("Auto • next landmark" if selected<0 else str(pois[selected][1])),Color.WHITE,13)
		label(Vector2(196,450),"Gold   Gravel alternative      •      N   Toggle map",AMBER,12)
		focus+=project(sim.position)*map_scale
		draw_line(focus,focus+Vector2.UP.rotated(-sim.yaw)*18,Color.WHITE,3)
		draw_circle(focus,6,Color("ef6438"))
		return
	draw_rect(Rect2(660,12,183,110),INK)
	label(Vector2(670,31),str(pois[destination][1])+"   "+str(roundi(distance))+" m",MINT,12)
	if selected>=0: label(Vector2(670,47),guidance,Color.WHITE,12)
	for road in 2:
		var line:=PackedVector2Array()
		for j in range(-2,18):
			var s:=fposmod(station+j*10*direction,A.LENGTH)
			if road==1 and A.spur(s)<1: continue
			var delta:Vector3=(A.point(s,A.spur(s) if road else 0.0)-sim.position).rotated(Vector3.UP,-sim.yaw)
			var pos:=Vector2(delta.x,delta.z)*0.33
			if absf(pos.x)<84 and pos.y<10 and pos.y>-48: line.append(focus+pos)
		if line.size()>1: draw_polyline(line,AMBER if road else MINT,3,true)
	draw_colored_polygon(PackedVector2Array([focus+Vector2(0,-8),focus+Vector2(5,5),focus+Vector2(-5,5)]),Color("fc7447"))
	label(Vector2(670,116),"%.1f L    %+.1f%%    N Map"%[fuel,tan(sim.grade)*100],AMBER,12)
	if near_pump: label(Vector2(646,144),"K off • F fuel • Y service",Color.WHITE,13)
