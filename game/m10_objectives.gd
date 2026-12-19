extends RefCounted
## Passive objective scoring. All motion, water, surfaces and engine state come
## from the real scene, and this object never writes to the car or its fuel.
const Alps = preload("res://alps.gd")
const IDS := ["free_roam","road_trip","off_road"]
const TRIP_NAMES := ["Summit Lookout","Bell Village"]
const TRIP_POINTS := [[380.0,1040.0,4900.0],[380.0,1600.0,5920.0]]
const TRIP_LABELS := [["Larch petrol forecourt","Lake viaduct","Summit lookout"],["Larch petrol forecourt","Pass tunnel","Bell village"]]
const TRAIL := [2510.0,3060.0,3660.0,3780.0]
const TRAIL_LABELS := ["Gravel ascent","Shallow ford","Ridge descent","Trail finish"]
const START_RADIUS := 25.0
const STOP_SPEED := 0.45
const STOP_SECONDS := 1.0
var mode_id := "free_roam"
var trip_id := 0
var stage := 0
var _station := 0.0
var _offset := 0.0
var _leg_metres := 0.0
var _trail_metres := 0.0
var _ford_metres := 0.0
var _dwell := 0.0
var _anchored := false
var _has_sample := false

func start(id: String, trip := 0) -> void:
	mode_id = id if id in IDS else "free_roam"
	trip_id = clampi(trip,0,TRIP_NAMES.size()-1) if mode_id=="road_trip" else 0
	stage = 0
	_station = suggested_start()
	_offset = 0
	invalidate_travel()

func invalidate_travel() -> void:
	# A recovery keeps banked stamps but starts the current leg over.
	_anchored = false
	_has_sample = false
	_leg_metres = 0.0
	_trail_metres = 0.0
	_ford_metres = 0.0
	_dwell = 0.0

func _count() -> int:
	match mode_id:
		"road_trip": return TRIP_POINTS[trip_id].size()
		"off_road": return TRAIL.size()
	return 0

func complete() -> bool:
	return _count() > 0 and stage >= _count()

func suggested_start() -> float:
	return 2220.0 if mode_id == "off_road" else 0.0

func _point(n: int) -> float:
	return float(TRAIL[n]) if mode_id == "off_road" else float(TRIP_POINTS[trip_id][n])

func _label(n: int) -> String:
	return String(TRAIL_LABELS[n]) if mode_id == "off_road" else String(TRIP_LABELS[trip_id][n])

func _anchor() -> float:
	return suggested_start() if stage == 0 else _point(stage-1)

func resume_station() -> float:
	# Road trips restore at the last stamped stop. The off-road route never
	# silently restores a vehicle into running water or on the wrong branch.
	return _anchor() if mode_id == "road_trip" else suggested_start()

func target_station() -> float:
	if mode_id == "free_roam" or complete(): return -1.0
	return _point(stage) if _anchored else _anchor()

func _delta(a: float,b: float) -> float:
	return fposmod(b-a+Alps.LENGTH*0.5,Alps.LENGTH)-Alps.LENGTH*0.5

func _near(a: float,b: float,m: float) -> bool:
	return absf(_delta(a,b)) <= m

func summary() -> String:
	if mode_id == "free_roam": return "Free Roam · Explore at your own pace"
	var title := "Road Trip / "+String(TRIP_NAMES[trip_id]) if mode_id == "road_trip" else "Off-road / Ridge Ford"
	if complete(): return title+" · Complete"
	var target := target_station()
	var distance := absf(_delta(_station,target))
	if not _anchored:
		var base_name := _label(stage-1) if stage>0 else ("Gravel fork" if mode_id=="off_road" else "Larch start")
		return "%s · Return to %s (%d m)" % [title,base_name,roundi(distance)]
	var hint := ""
	if mode_id == "road_trip":
		hint = " · pull right into the forecourt and stop" if stage == 0 else (" · stop for 1 s" if stage==2 else " · cross on the road")
	elif stage==1: hint = " · shallow side, under 22 km/h"
	elif stage==3: hint = " · stop on gravel for 1 s"
	else: hint = " · stay on the gravel track"
	var relative := "past stop" if _delta(_station,target) < -12.0 else "ahead"
	return "%s · %d/%d %s: %d m %s%s" % [title,stage+1,_count(),_label(stage),roundi(distance),relative,hint]

func snapshot() -> Dictionary:
	# No transient movement, position, reward or wallet is trusted on resume.
	return {"v":1,"mode":mode_id,"trip":trip_id,"stage":stage}

func restore(data: Dictionary) -> bool:
	if data.get("v",0)!=1 or typeof(data.get("mode")) != TYPE_STRING: return false
	var id := String(data.mode)
	if id not in IDS: return false
	var trip: Variant = data.get("trip")
	var n: Variant = data.get("stage")
	if not _safe_index(trip,TRIP_NAMES.size()-1) or (id!="road_trip" and int(trip)!=0): return false
	var limit: int = TRAIL.size() if id == "off_road" else (TRIP_POINTS[int(trip)].size() if id=="road_trip" else 0)
	if not _safe_index(n,limit): return false
	start(id,int(trip))
	stage = int(n)
	return true

func _safe_index(n: Variant,limit: int) -> bool:
	return (typeof(n)==TYPE_INT or typeof(n)==TYPE_FLOAT) and is_finite(float(n)) and float(n)>=0 and float(n)<=float(limit) and float(n)==floorf(float(n))

func step(dt: float,station: float,offset: float,speed_mps: float,surface: String,water_depth: float,on_foot := false,flooded := false) -> Dictionary:
	if mode_id=="free_roam" or complete(): return {}
	if not is_finite(dt) or dt<=0 or dt>0.5 or not is_finite(station) or not is_finite(offset) or not is_finite(speed_mps) or not is_finite(water_depth):
		invalidate_travel()
		return {}
	var s := fposmod(station,Alps.LENGTH)
	var ds := _delta(_station,s)
	var dx := offset - _offset
	_station=s
	_offset=offset
	if on_foot:
		# The parked car cannot cover distance, cross a gate or dwell on foot.
		_dwell=0
		_has_sample=false
		return {}
	if flooded and mode_id=="off_road":
		invalidate_travel()
		return {}
	if _has_sample and (absf(ds)>2.0+1.7*(absf(speed_mps)+4.0)*dt or absf(dx)>2.0+(absf(speed_mps)+4.0)*dt):
		invalidate_travel()
		return {}
	var logged := _has_sample
	_has_sample=true
	if not _anchored:
		if _near(s,_anchor(),START_RADIUS) and (mode_id != "off_road" or stage==0 or absf(offset-Alps.spur(s))<4.0):
			_anchored=true
		return {}
	if logged:
		# Net forward travel: repeatedly reversing and crossing a single spot
		# cannot create distance credit, nor can an input that claims zero speed.
		var motion_bound := absf(speed_mps)*dt*1.35
		var forward := clampf(ds,-motion_bound,motion_bound)
		_leg_metres=clampf(_leg_metres+forward,0.0,Alps.LENGTH)
		if mode_id=="off_road" and absf(offset-Alps.spur(s))<=3.6 and surface=="Gravel":
			_trail_metres=clampf(_trail_metres+forward,0.0,Alps.LENGTH)
			if stage==1 and water_depth>=0.08 and water_depth<=0.43 and absf(speed_mps)<=6.1:
				_ford_metres=clampf(_ford_metres+forward,0.0,40.0)
	var goal := _point(stage)
	var radius := (5.0 if mode_id=="off_road" and stage==1 else 12.0)
	if not _near(s,goal,radius):
		_dwell=0
		return {}
	var leg := absf(_delta(_anchor(),goal))
	# Tolerance accounts for a legal checkpoint window or restored spawn.
	if _leg_metres < maxf(0,leg-START_RADIUS-2.0*radius): return {}
	var stop := false
	if mode_id=="road_trip":
		if stage==0:
			if offset <8.0 or offset>24.0:
				_dwell=0
				return {}
			stop=true
		elif stage==1:
			if absf(offset)>5.0 or absf(speed_mps)>22.3: return {}
		else:
			if absf(offset)>12.0:
				_dwell=0
				return {}
			stop=true
	else:
		if absf(offset-Alps.spur(s))>3.6 or surface!="Gravel" or _trail_metres < maxf(0,leg*0.55 - 26.0):
			_dwell=0
			return {}
		if stage==1 and (_ford_metres<7.0 or water_depth<0.08 or water_depth>0.43 or absf(speed_mps)>6.1): return {}
		stop=stage==3
	if stop:
		_dwell = _dwell+dt if absf(speed_mps)<=STOP_SPEED else 0.0
		if _dwell+0.00001<STOP_SECONDS: return {}
	stage+=1
	_dwell=0
	_leg_metres=0
	_trail_metres=0
	_ford_metres=0
	var finished := complete()
	# Stable completion IDs let persistence deduplicate rewards if a save is
	# replayed; retracing a finished route by itself never issues another event.
	var id := "%s:%d:%d" % [mode_id,trip_id,stage]
	return {"checkpoint":true,"complete":finished,"event_id":id,"reward":(180 if mode_id=="off_road" else 120) if finished else 0}
