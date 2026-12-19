extends RefCounted
## Fixed-step, first-person foot controller. Motion's origin is the rear axle
## at y=0 even in the Alps: all proximity checks must compare planar positions.
## This object reads the car and streamed solids; it never moves/resets either.
const A = preload("res://alps.gd")
const J = preload("res://junction_layout.gd")
const Fleet = preload("res://m9_vehicles.gd")
const HEIGHT := 1.62
const RADIUS := 0.30
const SPEED := 2.10 # metres/second, not game kilometres/hour
const RANGE := 96.0 # inspection radius; world chunks continue following the parked car
const STOPPED := 0.15
const MAX_FRAME := 0.15
const SEGMENT := 0.10
const SILL := Vector3(1.16,0.0,-1.32)
const LANDING := Vector3(1.67,0.0,-1.32)
var on_foot := false
var position := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var message := ""
var _measure_id := ""
var _measure_scale := Vector2.ONE

func reset() -> void:
	on_foot = false
	position = Vector3.ZERO
	yaw = 0.0
	pitch = 0.0
	message = ""

func eye_position() -> Vector3:
	return position + Vector3.UP * HEIGHT

func look(delta_yaw: float, delta_pitch: float) -> void:
	if on_foot and is_finite(delta_yaw) and is_finite(delta_pitch):
		yaw = wrapf(yaw + delta_yaw, -PI, PI)
		pitch = clampf(pitch + delta_pitch, -1.20, 1.20)

static func planar_dist_sq(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()

static func stopped(sim) -> bool:
	return absf(sim.speed) <= STOPPED and absf(sim.lateral) <= STOPPED and absf(sim.yaw_rate) <= 0.1

func _dimensions(sim) -> Vector2:
	var id: String = sim.vehicle_id if "vehicle_id" in sim else "kaveri"
	if id != _measure_id:
		var p := Fleet.profile(id)
		_measure_scale = Vector2(float(p.width)/1.65,float(p.wheelbase)/2.4) if not p.is_empty() else Vector2.ONE
		_measure_id = id
	return _measure_scale

func _car_point(sim, local: Vector3) -> Vector3:
	var scale := _dimensions(sim)
	return sim.position + Vector3(local.x*scale.x,local.y,local.z*scale.y).rotated(Vector3.UP,sim.yaw)

func _supported(p: Vector3) -> Vector3:
	var station := A.station(p)
	var lat := A.offset_at(p,station)
	# The playable corridor ends before the first climbing mountainside band.
	# Use the deck within bridge limits; never sample the lake underneath.
	var dy := 0.0
	if absf(lat) > 4.65 and not J.blocks(station,lat):
		if absf(lat) <= 5.5:
			dy = -0.036
		elif A.forecourt(station) and lat > 4.5 and lat < 27:
			dy = -0.014
		elif A.spur(station)>0.0 and absf(lat-A.spur(station))<3.5:
			dy = -0.022
		else:
			var outer := 30.0 + (A.spur(station) if lat>0.0 else 0.0)
			dy = lerpf(-0.12,-0.16,clampf((absf(lat)-5.25)/(outer-5.25),0,1))
	p.y = A.altitude(station) + dy
	return p

func _clear(p: Vector3, sim, active: Dictionary, blocked: Callable) -> bool:
	if not p.is_finite() or planar_dist_sq(p,sim.position)>RANGE*RANGE:
		return false
	var s := A.station(p)
	var lat := A.offset_at(p,s)
	# Never enter the unstreamed world, water below decks, tunnel shell, or
	# the far mountain shell where the current M6 mesh has no walkable path.
	if lat < -29.0+RADIUS or lat > 29.0+A.spur(s)-RADIUS:
		return false
	if (A.bridge(s) or A.tunnel(s)) and absf(lat)>4.95-RADIUS:
		return false
	var id := posmod(floori(s/A.CELL),A.COUNT)
	if not active.has(id):
		return false
	for offset in [-1,0,1]:
		var key := posmod(id+int(offset),A.COUNT)
		if active.has(key):
			for solid in active[key][1]:
				var combined: float = float(solid[1])+RADIUS
				if planar_dist_sq(p,solid[0]) <= combined*combined:
					return false
	var local: Vector3 = (p-sim.position).rotated(Vector3.UP,-sim.yaw)
	var scale := _dimensions(sim)
	if absf(local.x)<0.84*scale.x+RADIUS and local.z> -2.91*scale.y-RADIUS and local.z<0.89*scale.y+RADIUS:
		return false
	return not blocked.is_valid() or not bool(blocked.call(p))

func _path_clear(from: Vector3, to: Vector3, sim, active: Dictionary, blocked: Callable) -> bool:
	var prior := _supported(from)
	var count := maxi(1,ceili(sqrt(planar_dist_sq(from,to))/SEGMENT))
	for i in range(count+1):
		var foot := _supported(from.lerp(to,float(i)/count))
		if not _clear(foot,sim,active,blocked):
			return false
		# A 16 cm step is enough for road edge/gravel; refuse steep discontinuities.
		if absf(foot.y-prior.y)>0.16+0.70*sqrt(planar_dist_sq(prior,foot)):
			return false
		prior = foot
	return true

func _deny(reason: String) -> bool:
	message = reason
	return false

func try_exit(sim, active: Dictionary, parking_brake: bool, blocked := Callable()) -> bool:
	if on_foot:
		return _deny("Already on foot.")
	if not stopped(sim) or not parking_brake:
		return _deny("Stop the car and apply the parking brake before exiting.")
	var landing := _car_point(sim,LANDING)
	if not _path_clear(_car_point(sim,SILL),landing,sim,active,blocked):
		return _deny("The driver's door is obstructed. Park somewhere clear.")
	position = _supported(landing)
	yaw = sim.yaw
	pitch = 0.0
	on_foot = true
	message = "On foot."
	return true

func try_enter(sim, active: Dictionary, blocked := Callable()) -> bool:
	if not on_foot:
		return _deny("Already in the car.")
	if not stopped(sim):
		return _deny("Wait for the car to stop.")
	var sill := _car_point(sim,SILL)
	if planar_dist_sq(position,sill)>1.45*1.45:
		return _deny("Walk back to the driver's door.")
	if not _path_clear(position,sill,sim,active,blocked):
		return _deny("The driver's door is obstructed.")
	on_foot = false
	message = "Back in the driver's seat."
	return true

func _advance(delta: Vector3, sim, active: Dictionary, blocked: Callable) -> bool:
	if delta.length_squared()<0.00000001:
		return false
	var target := _supported(position+delta)
	if not _path_clear(position,target,sim,active,blocked):
		return false
	position = target
	return true

func step(dt: float, move: Vector2, sim, active: Dictionary, blocked := Callable()) -> void:
	if not on_foot or dt <= 0.0 or not is_finite(dt) or not move.is_finite():
		return
	var stick := move.limit_length(1.0)
	var delta := Vector3(stick.x,0,-stick.y).rotated(Vector3.UP,yaw)*SPEED*minf(dt,MAX_FRAME)
	if delta.is_zero_approx():
		return
	var count := maxi(1,ceili(delta.length()/SEGMENT))
	var part := delta/count
	for i in count:
		if not _advance(part,sim,active,blocked):
			# Axis sweeps allow sliding alongside a building instead of sticking
			# to it. Don't grant the unconsumed blocked part on another axis.
			_advance(Vector3(part.x,0,0),sim,active,blocked)
			_advance(Vector3(0,0,part.z),sim,active,blocked)
