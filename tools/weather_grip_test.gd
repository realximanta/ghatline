extends SceneTree
const Alps = preload("res://alps.gd")
const Motion = preload("res://motion.gd")
const Car = preload("res://kaveri.gd")
const STEP := 1.0/60.0
var failures := 0

func check(label: String, ok: bool) -> void:
	if not ok:
		push_error(label)
		failures += 1
	else:
		print("PASS ",label)

func grip(s: float, x: float, wet: float, snow: float, temp := 12.0) -> float:
	var sim := Motion.new()
	sim.position = Alps.point(s,x)
	Alps.sample(sim,wet,snow,temp)
	return sim.grip

func rolling_car():
	var sim := Motion.new()
	sim.select(0)
	sim.speed = 12.0 # 43.2 km/h; same wheel/road relative speed for every run.
	sim.omega.fill(sim.speed/Car.RADIUS)
	sim.position = Alps.point(0)
	sim.yaw = Alps.heading(0)
	return sim

func braking(wet: float, snow: float, temp: float) -> float:
	var sim = rolling_car()
	var origin: Vector3 = sim.position
	for i in 720:
		Alps.sample(sim,wet,snow,temp)
		sim.step(STEP,0,1,0)
		if absf(sim.speed)<0.05:
			return sim.position.distance_to(origin)
	return INF

func cornering(wet: float, snow: float, temp: float) -> float:
	var sim = rolling_car()
	var initial: float = sim.yaw
	# Controlled comparison: hold each sampled surface constant for one second.
	Alps.sample(sim,wet,snow,temp)
	for i in 60:
		sim.step(STEP,0,0,1)
	return absf(sim.yaw-initial)

func _initialize() -> void:
	for row in [[100.,0.,"Dry",0.95],[550.,0.,"Wet",0.52],[3100.,Alps.spur(3100),"Gravel",0.61],[3100.,-16.,"Grass",0.39],[380.,16.,"Dry",0.95],[220.,21.,"Dry",0.95]]:
		var sim := Motion.new()
		sim.position = Alps.point(row[0],row[1])
		Alps.sample(sim)
		check("M5 defaults %s at %.0f / %.0f" % [row[2],row[0],row[1]],sim.surface==row[2] and sim.grip==row[3])
		Alps.sample(sim,1,1,-8)
		var reduced := sim.grip
		Alps.sample(sim,1,1,-8)
		check("snow below baseline, no compounding",sim.grip==reduced and sim.grip<row[3])
		Alps.sample(sim,0,0,12)
		check("returns to base",sim.surface==row[2] and sim.grip==row[3])
	check("surface wetness bounded and continuous",grip(100,0,-1,0)==0.95 and is_equal_approx(grip(100,0,0.5,0),0.735) and grip(100,0,2,0)==0.52)
	check("ice only with moisture, including map wet patches",grip(100,0,0,0,-8)==0.95 and is_equal_approx(grip(550,0,0,0,-8),0.16))
	var car := Motion.new()
	car.position = Alps.point(100)
	Alps.sample(car,1,0,-8)
	check("HUD calls out ice",car.surface=="Ice")
	Alps.sample(car,1,1,-8)
	check("HUD calls out snow",car.surface=="Snow")
	check("shelter inside both tunnels; blend at portal",grip(1600,0,1,1,-8)==0.95 and grip(8500,0,1,1,-8)==0.95 and grip(1550,0,1,0)>0.52 and grip(1550,0,1,0)<0.95)
	check("terrain outside tunnel roof remains exposed",grip(1600,-18,1,0)<grip(1600,-18,0,0))
	var stops := [braking(0,0,12),braking(1,0,12),braking(1,1,-5),braking(1,0,-5)]
	print("From 43.2 km/h: dry/wet/snow/ice stops (m): ",stops)
	check("four-wheel stop distances",is_finite(stops[3]) and stops[0]<stops[1] and stops[1]<stops[2] and stops[2]<stops[3])
	var turns := [cornering(0,0,12),cornering(1,0,12),cornering(1,1,-5),cornering(1,0,-5)]
	print("One-second steer yaw change dry/wet/snow/ice (rad): ",turns)
	check("less cornering response on ice than snow or warm asphalt",turns[0]>turns[1] and turns[1]>turns[2] and turns[2]>turns[3])
	quit(1 if failures else 0)
