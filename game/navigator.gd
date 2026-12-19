extends Control
const A = preload("res://alps.gd")
var mode := 0
var scene
var fuel := 21.0
var tank_capacity := 35.0
var direction := 1
var points := PackedVector2Array()
var branch := PackedVector2Array()
var metres := [0.0]
var station := 0.0
var near_pump := false
var destination := 0
var distance := 0.0
const INK := Color("10252bf2")
const MINT := Color("a9f4bc")
const AMBER := Color("ffbc59")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in range(0,12001,10):
		points.append(project(A.point(s)))
		if s>=2250 and s<=3950:
			branch.append(project(A.point(s,A.spur(s))))
		if s>0:
			metres.append(metres.back()+A.point(s).distance_to(A.point(s-10)))

func project(p: Vector3) -> Vector2:
	return Vector2(p.x+A.R,p.z)

func update(sim,dt: float,fill: bool) -> void:
	station = A.station(sim.position)
	var alignment := cos(sim.yaw-A.heading(station))
	if absf(alignment)>0.2:
		direction = 1 if alignment>0 else -1
	var x := A.offset_at(sim.position,station)
	near_pump = minf(absf(station-380),absf(station-7600))<14 and x>8 and x<24
	if sim.running:
		# Provisional consumption curve in litres/hour.
		fuel = maxf(0,fuel-dt*(0.72+sim.throttle*sim.rpm*0.0024)/3600)
		if fuel<=0:
			sim.running = false
	elif near_pump and absf(sim.speed)<0.1 and fill:
		fuel = minf(tank_capacity,fuel+dt*3)
	var best := A.LENGTH
	for i in A.POI.size():
		var gap := fposmod((A.POI[i]-station)*direction,A.LENGTH)
		if gap<best:
			best = gap
			destination = i
	var j := clampi(floori(station/10),0,1199)
	var here := lerpf(metres[j],metres[j+1],station/10-j)
	distance = fposmod((metres[int(A.POI[destination]/10)]-here)*direction,metres.back())

func label(p: Vector2,txt: String,color := Color.WHITE,px := 13) -> void:
	draw_string(ThemeDB.fallback_font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if mode==2:
		return
	var sim = scene.sim
	var focus := Vector2(751,96)
	if mode==1:
		draw_rect(Rect2(177,14,500,452),INK)
		focus = Vector2(427,238)
		draw_polyline(Transform2D(0,Vector2(0.086,0.086),0,focus)*points,MINT,3,true)
		draw_polyline(Transform2D(0,Vector2(0.086,0.086),0,focus)*branch,AMBER,3,true)
		for i in [1,2,3,6,7,8,10,12]:
			var p := focus+project(A.point(A.POI[i]))*0.086
			draw_circle(p,4,AMBER)
			label(p+Vector2(-35,-8),A.NAMES[i])
		label(Vector2(198,41),"VAL SERA   /   13.2 km",MINT,16)
		label(Vector2(196,450),"Gold   Gravel alternative      •      N   Toggle map")
		focus += project(sim.position)*0.086
		draw_line(focus,focus+Vector2.UP.rotated(-sim.yaw)*18,Color.WHITE,3)
		draw_circle(focus,6,Color("ef6438"))
		return
	draw_rect(Rect2(660,12,183,110),INK)
	label(Vector2(671,32),A.NAMES[destination]+"   "+str(roundi(distance))+" m",MINT)
	for track in 2:
		var line := PackedVector2Array()
		for j in range(-2,18):
			var s := fposmod(station+j*10*direction,A.LENGTH)
			var delta: Vector3 = (A.point(s,A.spur(s) if track else 0.0)-sim.position).rotated(Vector3.UP,-sim.yaw)
			var pos := Vector2(delta.x,delta.z)*0.33
			if absf(pos.x)<84 and pos.y<10 and pos.y> -58:
				line.append(focus+pos)
		if line.size()>1:
			draw_polyline(line,AMBER if track==0 else Color("d9ece6"),3,true)
	draw_colored_polygon(PackedVector2Array([focus+Vector2(0,-8),focus+Vector2(5,5),focus+Vector2(-5,5)]),Color("fc7447"))
	label(Vector2(670,116),"%.1f L    %+.1f%%    N Map" % [fuel,tan(sim.grade)*100],AMBER,12)
	if near_pump:
		label(Vector2(645,144),"Stop • K off • Hold F to fill",Color.WHITE)
