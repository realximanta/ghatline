extends SceneTree
## Deterministic scenarios; these are game measurements, not manufacturer figures.
const Sim := preload("res://dynamics.gd")
const Fleet := preload("res://m9_vehicles.gd")
const DT := 1.0/60.0
var total := 0
var failures := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		print("FAIL ",label)
		failures += 1

func scenario(id: String) -> Dictionary:
	var s := Sim.new()
	check("%s selects while stationary" % id, s.configure_vehicle(id) and s.vehicle_id == id)
	var spec := Fleet.profile(id)
	s.select(0)
	s.step(DT,0,0,0)
	var weight: float = s.normal[0]+s.normal[1]+s.normal[2]+s.normal[3]
	check("%s static load matches configured mass" % id, absf(weight - spec.mass*9.81)<0.01)
	check("%s wheel hardpoints match profile" % id,
		is_equal_approx(s.x[0]-s.x[2], spec.wheelbase) and is_equal_approx(s.y[0]-s.y[1],spec.track))
	check("%s bounded torque interpolation" % id,s.engine_torque(spec.rpm[2]) == spec.nm[2] and s.engine_torque(10000.0)==0)
	s.select(1)
	for i in 600:
		# Same shift policy, different engines. No free acceleration on reset.
		if s.rpm > spec.redline*0.76 and s.gear < 5:
			s.select(s.gear+1)
		s.step(DT,1,0,0)
	var v10 := s.speed*3.6
	check("%s launches, shifts and accelerates" % id, v10>30 and v10<150 and s.gear>=2)
	var straight_z := s.position.z
	check("%s stable flat-road launch" % id, straight_z<0 and absf(s.lateral)<0.001 and absf(s.yaw_rate)<0.001)
	# Braking, turning and bump response each start with an equilibrated,
	# neutral rolling chassis at exactly the same wheel/road speed.
	s = rolling(id,16.0)
	for i in 600:
		s.step(DT,0,0.43,0)
		if s.speed<0.05:
			break
	var stop := -s.position.z
	check("%s controlled braking from 57.6 km/h" % id,s.speed<0.05 and stop>6 and stop<50)
	s = rolling(id,12.0)
	for i in 48:
		s.step(DT,0,0,0.6)
	var angle := rad_to_deg(s.yaw)
	check("%s corner and body roll" % id,angle>5 and angle<55 and s.roll>0 and s.steer[0]>s.steer[1])
	s = rolling(id,12.0)
	s.bumps = true
	s.position.z = -236
	var peak := 0.0
	for i in 180:
		s.step(DT,0,0,0)
		peak = maxf(peak,absf(s.heave))
	check("%s travels and settles over 44 mm crest" % id, peak>0.004 and peak<0.08 and absf(s.heave)<0.003)
	print("%s | 10s launch %.2f km/h | 43%% brake %.2f m | 0.8s turn %.2f deg | crest heave %.3f m"%[id,v10,stop,angle,peak])
	return {"launch":v10,"stop":stop,"turn":angle,"bump":peak}

func rolling(id: String, velocity: float) -> RefCounted:
	var s := Sim.new()
	s.configure_vehicle(id)
	s.select(0)
	s.speed = velocity
	s.omega.fill(velocity/s.wheel_radius)
	return s

func split_traction(four: bool) -> float:
	var s := Sim.new()
	s.configure_vehicle("satpura")
	s.set_four_wheel(four)
	# Same rear tyres on a low-contact patch; only 4H can use front traction.
	s.m7_tyre_factors = [1.0,1.0,0.18,0.18]
	for i in 150:
		s.step(DT,0.7,0,0)
	return s.speed

func _initialize() -> void:
	var s := Sim.new()
	check("default hatchback",s.vehicle_id==Fleet.DEFAULT and Fleet.DEFAULT=="kaveri")
	check("unknown vehicle leaves chassis alone", not s.configure_vehicle("typo") and s.vehicle_id=="kaveri" and Fleet.profile("typo").is_empty())
	for id in ["kaveri","nilgiri","konkan"]:
		s.configure_vehicle(id)
		check("%s front-driven only"%id,s.driven_wheel(0) and s.driven_wheel(1) and not s.driven_wheel(2) and not s.set_four_wheel(true))
	s.configure_vehicle("satpura")
	check("Satpura starts in 2H RWD",s.driven_wheel(2) and s.driven_wheel(3) and not s.driven_wheel(0))
	check("4H engages all corners",s.set_four_wheel(true) and s.driven_wheel(0) and s.driven_wheel(1) and s.driven_wheel(2) and s.driven_wheel(3))
	s.speed = -0.7
	check("moving transfer and vehicle changes blocked",not s.set_four_wheel(false) and s.four_wheel and not s.configure_vehicle("kaveri"))
	var rwd := split_traction(false)
	var awd := split_traction(true)
	print("split traction, Satpura 2H/4H %.2f / %.2f m/s after 2.5s" % [rwd,awd])
	check("4H contributes tractive effort through front wheels",awd>rwd+0.8)
	var m := {}
	for id in Fleet.IDS:
		m[id] = scenario(id)
	for i in range(Fleet.IDS.size()):
		for j in range(i+1,Fleet.IDS.size()):
			var a: Dictionary = m[Fleet.IDS[i]]
			var b: Dictionary = m[Fleet.IDS[j]]
			check("demonstrably different turn or acceleration: %s / %s"%[Fleet.IDS[i],Fleet.IDS[j]],
				absf(a.turn-b.turn)>1.0 or absf(a.launch-b.launch)>3.6)
	check("off-roader needs more space than touring hatch under equal braking",
		m.satpura.stop>m.konkan.stop+1.5)
	check("touring hatch reacts more quickly than tall off-roader",
		m.konkan.turn>m.satpura.turn+3.0)
	check("chassis responses to a crest are distinct",
		absf(m.satpura.bump-m.konkan.bump)>0.001)
	# M2 reference replay: keep default Kaveri's existing acceleration and
	# climb within 1 cm/s; avoid platform-specific binary float equality.
	s = Sim.new()
	for i in 300:
		s.step(DT,1,0,0)
	check("original Kaveri five-second launch",absf(s.speed-10.94476795)<0.01)
	print("M9 dynamics: %d / %d passed" % [total-failures,total])
	quit(1 if failures else 0)
