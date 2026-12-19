extends RefCounted
## Cheap, deterministic regional landforms; no new textures, lights or nodes.
## New geometry is baked by the existing cell worker into three render batches.
const A = preload("res://alps.gd")
const LAKE_MID := 1250.0
const LAKE_SPAN := 850.0

static func _lake_u(s: float) -> float:
	return maxf(0.0,1.0-pow((s-LAKE_MID)/LAKE_SPAN,2))

static func lake_level() -> float:
	# Below even the lowest dry road segment along the entire shore.
	return A.altitude(LAKE_MID-LAKE_SPAN)-5.0

static func lake_bridge(s: float) -> bool:
	return A.region_id=="lago_bruma" and absf(s-LAKE_MID)<=105.0 and A.bridge(s)

static func _shore(u: float) -> float:
	return 53.0+50.0*(1.0-u)

static func water_point(s: float,x: float) -> Vector3:
	var p := A.point(s,x)
	p.y = lake_level()
	return p

static func append_inlet(cell,s: float,t: float) -> void:
	# Meets the shore mesh edge exactly: same level and no overlapping faces.
	cell.quad(water_point(s,-_shore(_lake_u(s))),water_point(t,-_shore(_lake_u(t))),
		water_point(t,140.0),water_point(s,140.0),Color("407683"))

static func ground_vertex(p: Vector3,s: float,side: int,k: int) -> Vector3:
	if A.region_id=="lago_bruma" and absf(s-LAKE_MID)<152.0 and k<=5 and (k>=2 or lake_bridge(s) or lake_bridge(s-1)):
		# Drop the riverbed under the viaduct; don't make the lake sit on a hill.
		var weight := smoothstep(0.0,48.0,152.0-absf(s-LAKE_MID))*clampf(float(6-k)*0.6,0.0,1.0)
		p.y = lerpf(p.y,minf(p.y,lake_level()-4.0),weight)
	if k<2:
		return p # Drivable shoulders and junctions stay exactly where sampled.
	if A.region_id=="lago_bruma" and side<0:
		var strength := _lake_u(s)
		if strength>0 and k<7:
			# The lake has one level across ALL cells. Lower only the lake
			# basin, not the fringes of the hills beyond its far shore.
			var depth := lake_level()-4.0-0.8*float(6-k)
			var basin_band: float = [0.,0.,0.74,1.,1.,1.,0.62,0.,0.][k]
			p.y = lerpf(p.y,minf(p.y,depth),smoothstep(0.0,0.45,strength)*basin_band)
	if A.region_id=="col_vetro":
		# Terraced, exposed highland rock with a consistent cell-seam trace.
		var kr := float(k-1)/7.0
		p.y += kr*(34.0+9.0*sin(s*0.0024)+12.0*sin(s*0.006+float(side)))
	return p

static func slope_tint(s: float,k: int,side: int,base: Color)->Color:
	if A.region_id=="col_vetro":
		if k>=7:
			return Color("cbd4d7")
		if k>=4:
			return Color("798184") if (floori(s/130)+side)%3==0 else Color("737c7f")
		return Color("939379") if k>1 else Color("858b63")
	return base

static func append_lake(cell,s:int,t:int)->void:
	# Soft ellipse cross-sections, shore differing in width along station.
	var u:=_lake_u(s)
	var v:=_lake_u(t)
	if u<=0 and v<=0:
		return
	var a:=_shore(u)
	var b:=_shore(v)
	var c:=a+120.0*u
	var d:=b+120.0*v
	var water_y:=lake_level()
	cell.quad(A.point(s,-a,water_y-A.altitude(s)),A.point(t,-b,water_y-A.altitude(t)),
		A.point(t,-d,water_y-A.altitude(t)),A.point(s,-c,water_y-A.altitude(s)),Color("407683"))
	# Narrow broken surface glints read as water, using the opaque terrain
	# batch instead of transparency/screen-space reflections on integrated GPUs.
	if s%30==0 and u>0.5 and v>0.5:
		var strip:=a+14.0+23.0*(0.5+0.5*cos(s*0.022))
		cell.quad(A.point(s,-strip,water_y+0.04-A.altitude(s)),A.point(t,-strip,water_y+0.04-A.altitude(t)),
			A.point(t,-strip-1.2,water_y+0.04-A.altitude(t)),A.point(s,-strip-1.2,water_y+0.04-A.altitude(s)),Color("68949c"))

static func append_features(cell,s: int,t: int)->void:
	if A.region_id=="lago_bruma":
		append_lake(cell,s,t)
		# Vineyard trellises in sheltered farmland. They are outside player
		# bounds, away from facilities; geometry is simple tinted instancing.
		if s>=4600 and s<5350 and s%40==0:
			for lateral in [-36.0,-39.0,-42.0]:
				cell.box(s,lateral,1.0,Vector3(0.15,2.2,0.15),Color("796a53"))
				cell.beam(A.point(s,lateral,1.15),A.point(s+38,lateral,1.15),0.5,1.05,Color("6a774d"))
	elif A.region_id=="col_vetro" and s>=3300 and s<4000 and s%25==0:
		# Snow fences above the rise: one brace and two slats per segment.
		var edge:=-34.0
		cell.box(s,edge,1.25,Vector3(0.30,3.15,0.28),Color("6f6253"))
		for y in [0.75,1.65]:
			cell.beam(A.point(s,edge,y),A.point(s+24,edge,y),0.12,0.30,Color("8f7e66"))
