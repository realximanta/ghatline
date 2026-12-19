extends SceneTree
const A = preload("res://alps.gd")
const Motion = preload("res://motion.gd")
const Walk = preload("res://m8_walk.gd")
const Stream = preload("res://stream.gd")
const DT := 1.0/60
var failures := 0
var checks := 0

func check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func car_at(station: float, lateral:=0.0):
	var car := Motion.new()
	car.position = A.point(station,lateral)
	car.position.y = 0.0
	car.yaw = A.heading(station)
	return car

func loaded() -> Dictionary:
	var active := {}
	for i in A.COUNT:
		active[i] = [null,[]]
	return active

func snap(c) -> Array:
	return [c.position,c.speed,c.lateral,c.yaw,c.yaw_rate,c.running,c.gear,c.rpm,c.throttle,c.clutch,c.heave,c.omega.duplicate()]

func _initialize() -> void:
	var world := loaded()
	var w := Walk.new()
	var c = car_at(4900)
	c.gear = 3
	var before := snap(c)
	check("handbrake mandatory",not w.try_exit(c,world,false) and not w.on_foot)
	c.speed = -1.5
	check("reverse exit refused",not w.try_exit(c,world,true))
	c.speed = 0.0
	c.lateral = 3.0
	check("sideways exit refused",not w.try_exit(c,world,true))
	c.lateral = 0.0
	c.yaw_rate = 0.4
	check("spinning exit refused",not w.try_exit(c,world,true))
	c.yaw_rate = 0.0
	check("unknown cell refused",not w.try_exit(c,{},true))
	check("external obstruction veto",not w.try_exit(c,world,true,func(_p): return true))
	var expected: Vector3 = c.position + Walk.LANDING.rotated(Vector3.UP,c.yaw)
	var cell := floori(A.station(expected)/A.CELL)
	world[cell][1] = [[expected,0.16]]
	check("obstacle beside door",not w.try_exit(c,world,true))
	world[cell][1] = []
	check("exit from rest",w.try_exit(c,world,true) and w.on_foot)
	check("uses render deck (not axle y)",w.position.y>50 and absf(w.position.y-A.altitude(A.station(expected)))<0.03)
	check("right driver door",Walk.planar_dist_sq(w.position,expected)<0.00001)
	check("first person at eye height",is_equal_approx(w.eye_position().y-w.position.y,Walk.HEIGHT))
	check("second exit ignored",not w.try_exit(c,world,true))
	check("car untouched on exit",snap(c)==before)
	var out := w.position
	w.look(PI,100)
	check("pitch clamp",is_equal_approx(w.pitch,1.20))
	w.look(-PI,-100)
	check("opposite pitch clamp",is_equal_approx(w.pitch,-1.20))
	w.look(0,1.2)
	for n in 60:
		w.step(DT,Vector2(0,1),c,world)
	check("forward follows car heading",Vector3.FORWARD.rotated(Vector3.UP,c.yaw).dot(w.position-out)>2.06)
	check("cannot reach door from front of car",not w.try_enter(c,world))
	for n in 60:
		w.step(DT,Vector2(0,-1),c,world)
	check("can walk back",Walk.planar_dist_sq(out,w.position)<0.01)
	w.step(1.0,Vector2(1,1),c,world)
	check("stalls capped; diagonals normalized",sqrt(Walk.planar_dist_sq(w.position,out))<0.32)
	c.speed = 1
	check("cannot board moving car",not w.try_enter(c,world))
	c.speed = 0
	check("cannot enter obstructed crossing",not w.try_enter(c,world,func(_p): return true))
	check("round trip",w.try_enter(c,world) and not w.on_foot)
	check("camera state and car independent",snap(c)==before)
	var seated := w.position
	w.step(DT,Vector2.RIGHT,c,world)
	check("seated no movement",w.position==seated)
	check("reset does not mutate car",snap(c)==before)
	w.reset()
	check("walker reset",not w.on_foot and w.position==Vector3.ZERO and w.message=="")
	var bridge_car = car_at(1080,3.8)
	check("no exit into bridge railing/lake",not w.try_exit(bridge_car,world,true))
	var tunnel_car = car_at(1650,3.8)
	check("no exit through tunnel wall",not w.try_exit(tunnel_car,world,true))
	# Use the real streamed terrain and actual solids at game spawn.
	var stream := Stream.new()
	stream.load_at(0,1,true)
	var spawn = car_at(0)
	check("real streamed spawn supports walking",w.try_exit(spawn,stream.active,true))
	check("station zero wrap resolves neighbors",A.station(w.position)<5 or A.station(w.position)>11995)
	check("real-area re-entry",w.try_enter(spawn,stream.active))
	stream.free()
	var flat = car_at(50)
	flat.yaw = 0.0
	check("flat reference exit",w.try_exit(flat,world,true))
	var edge := w.position
	for n in 120:
		w.step(DT,Vector2.LEFT,flat,world)
	var local: Vector3 = w.position-flat.position
	check("cannot walk across car cabin",local.x>1.1 and local.x<=Walk.LANDING.x)
	w.position=edge
	var obstruction := edge + Vector3.FORWARD*1.2
	world[floori(A.station(obstruction)/A.CELL)][1] = [[obstruction,0.2]]
	for n in 120:
		w.step(DT,Vector2(0,1),flat,world)
	check("blocked by streamed cylinder before centre",w.position.z>obstruction.z+0.43)
	var parked := w.position
	w.step(DT,Vector2(0,1),flat,world,func(_p): return true)
	check("dynamic obstruction checked during walking",w.position==parked)
	w.position = edge
	w.position.x += Walk.RANGE+1
	check("boundary denied beyond supported inspection area",not w._clear(w.position,flat,world,Callable()))
	print("M8 walking checks: ",checks,", failures: ",failures)
	quit(1 if failures else 0)
