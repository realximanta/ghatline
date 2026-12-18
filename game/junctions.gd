extends RefCounted
## Val Sera M5. Rules here describe the fictional region; not guidance for real roads.
const A = preload("res://alps.gd")
const L = preload("res://junction_layout.gd")
const PERIOD := 40.0
# A small bounded scan, independent of world length or spawned traffic count.
const LINES := [
	["larch_main_up","signal_main",L.MAIN_PLUS,1],
	["larch_main_down","signal_main",L.MAIN_MINUS,-1],
	["larch_side","signal_side",L.SIGNAL_S,0],
	["larch_stop","stop",L.STOP_S,0],
	["ridge_yield_down","yield",L.YIELD_LOW,-1],
	["ridge_yield_up","yield",L.YIELD_HIGH,1]
]

static func signal_phase(time_s: float, side: bool=false) -> String:
	var t := fposmod(time_s,PERIOD)
	# All-red between competing movements, including wrap back to main green.
	if side:
		if t>=24.0 and t<34.0:
			return "green"
		if t>=34.0 and t<37.0:
			return "amber"
	else:
		if t<19.0:
			return "green"
		if t<22.0:
			return "amber"
	return "red"

static func direction_at(s: float, lane_sign: int, spur: bool=false) -> Vector3:
	if lane_sign==0:
		return -A.right(s)
	var v := A.point(s+0.5,A.spur(s+0.5) if spur else 0.0)-A.point(s-0.5,A.spur(s-0.5) if spur else 0.0)
	v.y = 0.0
	return v.normalized()*lane_sign

static func sign_anchors() -> Array:
	var anchors: Array = []
	for row in LINES:
		var kind: String = row[1]
		var s: float = row[2]
		var lane_sign: int = row[3]
		var display_s := s+4.6 if lane_sign==0 else s
		var x := L.SIDE_LINE_X+1.2 if lane_sign==0 else lane_sign*5.8
		if kind=="yield":
			# At the lower marker the inside shoulder overlaps the main road.
			# Place its advance sign where the separating verge is wide enough.
			if lane_sign<0:
				display_s = s+45.0
			x = A.spur(display_s)+lane_sign*4.0
		anchors.append({"kind":kind,"station":display_s,"lateral":x,"direction":direction_at(display_s,lane_sign,kind=="yield")})
	for sign_dir in [-1,1]:
		var s: float = L.SIGNAL_S-sign_dir*48.0
		anchors.append({"kind":"junction","station":s,"lateral":sign_dir*5.8,"direction":direction_at(s,sign_dir)})
	return anchors

static func signed_station_delta(to_s: float, from_s: float) -> float:
	return wrapf(to_s-from_s,-0.5*A.LENGTH,0.5*A.LENGTH)

static func main_conflict(merge_station: float, main_stations: Array) -> bool:
	for value in main_stations:
		if absf(signed_station_delta(merge_station,float(value)))<=42.0:
			return true
	return false

## Forward reference-station metres to a blocking NPC line, INF when clear.
## main_stations is the snapshot of through vehicles (and the player if on
## the mainline). A minor-road vehicle yields only to a real conflicting user.
static func traffic_control_limit(s: float, direction: int, on_spur: bool, time_s: float, main_stations: Array=[]) -> float:
	if direction==0:
		return INF
	var target := L.MAIN_PLUS if direction>0 else L.MAIN_MINUS
	if on_spur:
		target = L.YIELD_HIGH if direction>0 else L.YIELD_LOW
		var merge := L.MERGE_HIGH if direction>0 else L.MERGE_LOW
		if s<L.YIELD_LOW-200.0 or s>L.YIELD_HIGH+200.0 or not main_conflict(merge,main_stations):
			return INF
		# If a new vehicle arrives after we passed the advance line, still
		# yield just before the confluence; never stop inside the conflict.
		if signed_station_delta(target,s)*signi(direction)<-0.001:
			target = merge-direction*8.0
	elif signal_phase(time_s)=="green":
		return INF
	var d := signed_station_delta(target,s)*signi(direction)
	return d if d>=-0.001 and d<=220.0 else INF

## Samples for enforcement. All offsets are at the actual vehicle position;
## road station alone must never penalize someone on a parallel road.
## before/after: signed physical metres upstream of crossing plane.
static func player_approaches(previous: Vector3, current: Vector3) -> Array:
	var out: Array = []
	var motion := Vector2(current.x-previous.x,current.z-previous.z)
	if motion.length_squared()>225.0:
		return out  # recovery / teleport, never a physical crossing
	var s0 := A.station(previous)
	var s1 := A.station(current)
	var x0 := A.offset_at(previous,s0)
	var x1 := A.offset_at(current,s1)
	for row in LINES:
		var kind: String = row[1]
		var s: float = row[2]
		var dir: int = row[3]
		var ds1 := signed_station_delta(s,s1)
		if absf(ds1)>45.0:
			continue
		var ds0 := signed_station_delta(s,s0)
		var side := dir==0
		var before: float
		var after: float
		var lateral_ok := false
		var passed_lane := false
		if side:
			before = x0-L.SIDE_LINE_X
			after = x1-L.SIDE_LINE_X
			# Station increases on the right side of an inward-bound connector.
			lateral_ok = -ds1 >= -0.12 and -ds1 <= L.HALF+0.22
			var u := clampf(before/maxf(before-after,0.0001),0,1)
			var tx := -lerpf(ds0,ds1,u)
			passed_lane = tx >= -0.12 and tx <= L.HALF+0.22
		else:
			var scale_m := A.point(s-0.5).distance_to(A.point(s+0.5))
			before = ds0*dir*scale_m
			after = ds1*dir*scale_m
			var spur := kind=="yield"
			var l0 := (x0-(A.spur(s0) if spur else 0.0))*dir
			var l1 := (x1-(A.spur(s1) if spur else 0.0))*dir
			var half := 3.55 if spur else 4.65
			lateral_ok = l1>=-0.08 and l1<=half
			var u := clampf(before/maxf(before-after,0.0001),0,1)
			var at_line := lerpf(l0,l1,u)
			passed_lane = at_line>=-0.08 and at_line<=half
		var crossed := before>0.0 and after<=0.0 and passed_lane
		if not crossed and (not lateral_ok or after < -10.0 or after > 43.0):
			continue
		out.append({"id":row[0],"kind":kind,"before":before,"after":after,
				"lateral_ok":lateral_ok,"crossed":crossed,"side":side,
				"conflict_station":(L.MERGE_HIGH if dir>0 else L.MERGE_LOW) if kind=="yield" else s})
	return out
