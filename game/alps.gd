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

# Fraction of outdoor weather reaching the road. Blend over the first 20 m
# inside each portal; outside the roof span adjacent terrain remains exposed.
static func weather_exposure(s: float, lateral: float) -> float:
	if absf(lateral) > 6.2 or not tunnel(s):
		return 1.0
	var depth := minf(s-1540.0,1800.0-s) if s<1800 else minf(s-8440.0,8760.0-s)
	return 1.0-smoothstep(0.0,20.0,depth)

# Gameplay tyre coefficients (not measured tyre data). Sample each tick from
# the underlying terrain and persistent surface water/snow, never last tick's μ.
const PAVEMENT_GRIP := [0.95,0.52,0.31,0.16]
const GRAVEL_GRIP := [0.61,0.49,0.32,0.23]
const GRASS_GRIP := [0.39,0.27,0.22,0.16]

static func sample(car, wetness := 0.0, snow_cover := 0.0, temperature_c := 12.0) -> void:
	var s := station(car.position)
	var lateral := offset_at(car.position,s)
	car.grade = slope(car.position,car.yaw)
	car.bumps = false
	var paved := absf(lateral)<=4.6 or SideRoad.blocks(s,lateral) or (forecourt(s) and lateral>0 and lateral<27)
	# Dry, saturated, snow and frozen grip endpoints for each substrate.
	var limits: Array
	var permanent_wet := false
	if paved:
		permanent_wet = wet(s)
		car.surface = "Wet" if permanent_wet else "Dry"
		limits = PAVEMENT_GRIP
	elif spur(s)>0 and absf(lateral-spur(s))<3.6:
		car.surface = "Gravel"
		limits = GRAVEL_GRIP
	else:
		car.surface = "Grass"
		limits = GRASS_GRIP

	var exposure := weather_exposure(s,lateral)
	var water := 1.0 if permanent_wet else clampf(wetness,0.0,1.0)*exposure
	var snow := clampf(snow_cover,0.0,1.0)*exposure
	# Below freezing, an existing film can ice over; snow mostly masks the
	# film, but compacted snow still loses some traction in deep cold.
	var freeze := smoothstep(0.0,5.0,-temperature_c)
	var ice := freeze*lerpf(water,0.42,snow)
	var grip := lerpf(lerpf(limits[0],limits[1],water),limits[2],snow)
	car.grip = lerpf(grip,limits[3],ice)
	if paved:
		if snow >= 0.35:
			car.surface = "Snow"
		elif ice >= 0.45:
			car.surface = "Ice"
		elif water >= 0.18:
			car.surface = "Wet"

static func route_length(start: float, end: float, branch := false) -> float:
	var total := 0.0
	var prev := point(start,spur(start) if branch else 0.0)
	for i in range(int(start)+1,int(end)+1):
		var p := point(i,spur(i) if branch else 0.0)
		total += prev.distance_to(p)
		prev = p
	return total
