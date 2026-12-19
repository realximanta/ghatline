extends Node3D
## Offline hitchhikers. No later career/fare dependency, AI physics bodies or
## writes to the car simulation. All lengths are in metres; speed is in m/s.
const Alps = preload("res://alps.gd")

signal boarded(rider_id: String, stop_id: String)
signal alighted(rider_id: String, stop_id: String)

const STOPS := [
	{"id":"larch", "name":"Larch village", "s":138.0, "x":7.7},
	{"id":"larch_petrol", "name":"Larch petrol", "s":392.0, "x":10.5},
	{"id":"bell", "name":"Bell village", "s":5929.0, "x":7.7},
	{"id":"pine_petrol", "name":"Pine petrol", "s":7612.0, "x":10.5},
]
const RIDERS := [
	{"id":"mira", "name":"Mira", "from":0, "to":1, "coat":"b56d46"},
	{"id":"luca", "name":"Luca", "from":2, "to":3, "coat":"50847f"},
]
const STOP_RANGE := 2.9
const DOOR_RANGE := 4.7
const STOPPED := 0.2
const DRAW_RANGE := 110.0
const DEPART_SECONDS := 5.0
const SEAT := Vector3(-0.36,0.48,-1.19) # Front left; driver stays on the right.
var _riding := -1
var _done := PackedByteArray([0,0])
var _departure := PackedFloat32Array([0.0,0.0])
var _clock := 0.0
var _body: Node3D
var _occupant: Node3D
var _walkers := {}
var _palette := {}
var _shapes := {}
var _signs := {}

static func stop_position(index: int) -> Vector3:
	var stop: Dictionary = STOPS[index]
	return Alps.point(float(stop.s), float(stop.x), 0.0)

func seated_count() -> int:
	return int(_riding >= 0)

func status() -> String:
	if _riding < 0:
		return ""
	var rider: Dictionary = RIDERS[_riding]
	return "%s aboard · Drop off: %s (route %d m)" % [rider.name, STOPS[rider.to].name, roundi(float(STOPS[rider.to].s))]

func attach_vehicle(body: Node3D) -> void:
	if _body == body and is_instance_valid(_occupant) == (_riding >= 0):
		return
	_clear_seat()
	_body = body
	_show_seat()

func _clear_seat() -> void:
	# Explicit detach: an old queued child should not render or keep a stale
	# passenger visible across immediate reattachment or scene teardown.
	if is_instance_valid(_occupant):
		var mount := _occupant.get_parent()
		if mount:
			mount.remove_child(_occupant)
		_occupant.free()
	_occupant = null

func _show_seat() -> void:
	if _riding >= 0 and is_instance_valid(_body) and not is_instance_valid(_occupant):
		_occupant = _person(_riding,true)
		_occupant.name = "SeatedPassenger"
		_body.add_child(_occupant)
		_occupant.position = SEAT

func _exit_tree() -> void:
	_clear_seat()

static func _flat_sq(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length_squared()

func _offer(on_foot: bool, foot: Vector3, car: Vector3, speed: float) -> int:
	if not on_foot or not is_finite(speed) or not foot.is_finite() or not car.is_finite() or absf(speed) > STOPPED:
		return -1
	if _flat_sq(foot,car) > DOOR_RANGE*DOOR_RANGE:
		return -1
	for i in RIDERS.size():
		if _done[i] or (_riding >= 0 and i != _riding):
			continue
		var rider: Dictionary = RIDERS[i]
		var target := stop_position(int(rider.to if _riding >= 0 else rider.from))
		if absf(foot.y-target.y) <= 2.5 and _flat_sq(foot,target) <= STOP_RANGE*STOP_RANGE:
			return i
	return -1

func prompt(on_foot: bool, foot: Vector3, car: Vector3, speed: float) -> String:
	var i := _offer(on_foot,foot,car,speed)
	if i < 0:
		return ""
	var rider: Dictionary = RIDERS[i]
	if _riding >= 0:
		return "Drop off %s at %s" % [rider.name, STOPS[rider.to].name]
	return "Talk to %s: give a lift to %s" % [rider.name, STOPS[rider.to].name]

func interact(on_foot: bool, foot: Vector3, car: Vector3, speed: float) -> String:
	var i := _offer(on_foot,foot,car,speed)
	if i < 0:
		return ""
	var rider: Dictionary = RIDERS[i]
	if _riding >= 0:
		_riding = -1
		_done[i] = 1
		_departure[i] = DEPART_SECONDS
		_clear_seat()
		_update_rider(i,foot)
		alighted.emit(rider.id, STOPS[rider.to].id)
		return "%s: Thanks for the lift to %s!" % [rider.name, STOPS[rider.to].name]
	_riding = i
	_remove_walker(i)
	_show_seat()
	boarded.emit(rider.id,STOPS[rider.from].id)
	return "%s: %s, please. Thank you!" % [rider.name, STOPS[rider.to].name]

func step(dt: float, viewer: Vector3) -> void:
	if not viewer.is_finite() or not is_finite(dt) or dt < 0:
		return
	_clock = fmod(_clock+dt,1024.0*PI)
	for i in RIDERS.size():
		_departure[i] = maxf(0.0,_departure[i]-dt)
		_update_rider(i,viewer)
	for i in STOPS.size():
		var p := stop_position(i)
		if _flat_sq(p,viewer) > DRAW_RANGE*DRAW_RANGE:
			if _signs.has(i):
				_signs[i].free()
				_signs.erase(i)
		elif not _signs.has(i):
			var marker := Node3D.new()
			marker.name = "LiftStop%d" % i
			add_child(marker)
			_signs[i] = marker
			# A roadside lift-stop sign: original geometry, no label viewport.
			marker.position = p+Alps.right(float(STOPS[i].s))*0.8
			marker.rotation.y = Alps.heading(float(STOPS[i].s))
			_part(marker,"box","66574b",Vector3(0,0.83,0),Vector3(0.055,1.65,0.055))
			_part(marker,"box","285863",Vector3(0,1.65,0),Vector3(0.52,0.47,0.075))
			_part(marker,"box","ead69e",Vector3(0,1.64,0),Vector3(0.34,0.065,0.09))

func _remove_walker(i: int) -> void:
	if _walkers.has(i):
		_walkers[i].free()
		_walkers.erase(i)

func _update_rider(i: int, viewer: Vector3) -> void:
	if _riding == i or (_done[i] != 0 and _departure[i] <= 0.0):
		_remove_walker(i)
		return
	var rider: Dictionary = RIDERS[i]
	var stop: Dictionary = STOPS[rider.to if _done[i] else rider.from]
	# Pace along the verge, never toward the traffic lane. Alighted pedestrians
	# stroll off along the apron, then leave the simulation for this trip.
	var phase := _clock*1.85+i
	var shift := 0.52*sin(phase)
	if _done[i]:
		shift = (DEPART_SECONDS - _departure[i])*0.85
	var s := float(stop.s)+shift
	var p := Alps.point(s,float(stop.x),-0.07)
	if _flat_sq(viewer,p) > DRAW_RANGE*DRAW_RANGE:
		_remove_walker(i)
		return
	if not _walkers.has(i):
		var new_person := _person(i,false)
		new_person.name = "Pedestrian_%s" % rider.id
		add_child(new_person)
		_walkers[i] = new_person
	var actor: Node3D = _walkers[i]
	actor.position = p
	var facing := Alps.heading(float(stop.s))
	if not _done[i]:
		facing += PI*(0.5-0.5*tanh(cos(phase)*2.0))
	actor.rotation.y = facing
	var swing := 0.16*sin(phase*2.0)
	actor.get_node("LegL").rotation.x = swing
	actor.get_node("LegR").rotation.x = -swing

func _part(parent: Node3D, form: String, color: String, at: Vector3, size: Vector3) -> MeshInstance3D:
	if not _shapes.has(form):
		if form == "round":
			var sphere := SphereMesh.new()
			sphere.radial_segments = 8
			sphere.rings = 3
			sphere.radius = 0.5
			sphere.height = 1.0
			_shapes[form] = sphere
		else:
			_shapes[form] = BoxMesh.new()
	if not _palette.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = 1.0
		_palette[color] = mat
	var piece := MeshInstance3D.new()
	piece.mesh = _shapes[form]
	piece.material_override = _palette[color]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	piece.position = at
	piece.scale = size
	return piece

func _person(i: int, seated: bool) -> Node3D:
	var actor := Node3D.new()
	var hips := 0.0 if seated else 0.82
	var coat: String = RIDERS[i].coat
	_part(actor,"round",coat,Vector3(0,hips+0.26,0),Vector3(0.43,0.58,0.30))
	_part(actor,"round","ad7860",Vector3(0,hips+0.64,-0.01),Vector3(0.24,0.29,0.23))
	_part(actor,"round","463935",Vector3(0,hips+0.74,0.015),Vector3(0.25,0.14,0.24))
	for side in [-1,1]:
		var sign_x := float(side)
		_part(actor,"round",coat,Vector3(sign_x*0.217,hips+0.24,-0.015),Vector3(0.13,0.43,0.14))
		var leg := Node3D.new()
		leg.name = "LegL" if side == -1 else "LegR"
		actor.add_child(leg)
		leg.position = Vector3(sign_x*0.10,hips,0)
		if seated:
			_part(leg,"round","343e4c",Vector3(0,0,-0.16),Vector3(0.15,0.18,0.43))
		else:
			_part(leg,"round","343e4c",Vector3(0,-0.39,0),Vector3(0.17,0.80,0.21))
	return actor
