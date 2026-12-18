extends RefCounted
const SideRoad = preload("res://junction_layout.gd")
# Station is the arc coordinate on a reference circle, not odometer distance.
const LENGTH := 12000.0
const R := LENGTH/TAU
const CELL := 200
const COUNT := 60
const ORIGIN := Vector3(-R,0,0)
const POI := [120,380,1040,1600,2250,3100,3950,4900,5920,6680,7600,8500,9650,10700,11400]
const NAMES := ["Larch village","Petrol","Lake viaduct","Pass tunnel","Gravel fork","Ridge","Rejoin","Summit","Bell village","Pine gorge","Petrol","Stone tunnel","Lake crossing","Meadow","Larch pass"]

static func station(p: Vector3) -> float:
	return fposmod(atan2(-p.z,p.x+R)*R,LENGTH)

static func right(s: float) -> Vector3:
	return Vector3(cos(s/R),0,-sin(s/R))

static func radius(s: float) -> float:
	var a := s/R
	return R+94*(1-cos(3*a))+36*(1-cos(11*a))+13*(1-cos(29*a))+6*sin(47*a)*sin(5*a)

static func altitude(s: float) -> float:
	var a := s/R
	return 58*(1-cos(a))+9*(1-cos(6*a))+3*(1-cos(13*a))

static func spur(s: float) -> float:
	if s<=2250 or s>=3950:
		return 0
	return 94*pow(sin(PI*(s-2250)/1700),2)+8*pow(sin(PI*(s-2250)/1700),2)*sin(s*0.014)

static func point(s: float, offset := 0.0, dy := 0.0) -> Vector3:
	return ORIGIN+right(s)*(radius(s)+offset)+Vector3.UP*(altitude(s)+dy)

static func heading(s: float, branch := false) -> float:
	var v := point(s+1,spur(s+1) if branch else 0.0)-point(s-1,spur(s-1) if branch else 0.0)
	return atan2(-v.x,-v.z)

static func offset_at(p: Vector3,s: float) -> float:
	return Vector2(p.x+R,p.z).length()-radius(s)

static func bridge(s: float) -> bool:
	return (s>=1000 and s<1160) or (s>=9560 and s<9780)

static func tunnel(s: float) -> bool:
	return (s>=1540 and s<1800) or (s>=8440 and s<8760)

static func village(s: float) -> bool:
	return (s>=65 and s<265) or (s>=5700 and s<6100) or (s>=10600 and s<10780)

static func forecourt(s: float) -> bool:
	return absf(s-380)<40 or absf(s-7600)<40

static func wet(s: float) -> bool:
	return s>=500 and s<800 or s>=6420 and s<6900

static func slope(p: Vector3, yaw: float) -> float:
	var v := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	return atan((altitude(station(p+v))-altitude(station(p-v)))*0.5)

static func sample(car) -> void:
	var s := station(car.position)
	var lateral := offset_at(car.position,s)
	car.grade = slope(car.position,car.yaw)
	car.bumps = false
	if absf(lateral)<=4.6 or SideRoad.blocks(s,lateral) or (forecourt(s) and lateral>0 and lateral<27):
		car.surface = "Wet" if wet(s) else "Dry"
		car.grip = 0.52 if wet(s) else 0.95
	elif spur(s)>0 and absf(lateral-spur(s))<3.6:
		car.surface = "Gravel"
		car.grip = 0.61
	else:
		car.surface = "Grass"
		car.grip = 0.39

static func route_length(start: float, end: float, branch := false) -> float:
	var total := 0.0
	var prev := point(start,spur(start) if branch else 0.0)
	for i in range(int(start)+1,int(end)+1):
		var p := point(i,spur(i) if branch else 0.0)
		total += prev.distance_to(p)
		prev = p
	return total
