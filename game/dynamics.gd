extends RefCounted
const Car = preload("res://kaveri.gd")
const RAD := TAU/60.0
const G := 9.81
var position := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var lateral := 0.0
var yaw_rate := 0.0
var rack := 0.0
var heave := 0.0
var pitch := 0.0
var roll := 0.0
var vz := 0.0
var pitch_rate := 0.0
var roll_rate := 0.0
var x := [Car.FRONT, Car.FRONT, Car.FRONT-Car.WHEELBASE, Car.FRONT-Car.WHEELBASE]
var y := [Car.TRACK/2,-Car.TRACK/2,Car.TRACK/2,-Car.TRACK/2]
var omega := [0.0,0.0,0.0,0.0]
var compression := [0.0,0.0,0.0,0.0]
var normal := [0.0,0.0,0.0,0.0]
var slip := [0.0,0.0,0.0,0.0]
var steer := [0.0,0.0,0.0,0.0]
var gear := 1
var assist := true
var clutch := 0.0 # 0 disconnected, 1 coupled
var engine := 900.0*RAD
var running := true
var throttle := 0.0
var transferred := 0.0
var grip := 0.95
var m7_engine_factor := 1.0
var m7_tyre_factors := [1.0,1.0,1.0,1.0]
var grade := 0.0
var bumps := false
var rpm: float:
	get: return engine/RAD

func select(next: int) -> bool:
	if next < -1 or next > 5 or (not assist and clutch > 0.1):
		return false
	if next*speed < -0.6:
		return false
	gear = next
	return true

func powertrain(h: float, gas: float, pedal: float, starter: bool) -> float:
	throttle = move_toward(throttle,gas,4.0*h)
	var ratio: float = Car.RATIOS[gear+1]*Car.FINAL
	var target := 1.0-pedal
	if assist:
		target *= clampf((rpm-850.0)/750.0,0.0,1.0) if absf(speed*ratio/Car.RADIUS) < 105.0 else 1.0
		if gas == 0.0 and absf(speed*ratio/Car.RADIUS) < 95.0:
			target = 0.0
	clutch = move_toward(clutch,target,h*(7.0 if target < clutch else 1.8))
	var torque := -9.0-0.031*engine
	if running and rpm < 6450:
		var governor := clampf((940.0-rpm)/250.0,0,0.7)
		torque += Car.torque(rpm)*maxf(governor,throttle)*m7_engine_factor
	if starter and not running:
		torque += 48.0
	engine = maxf(0,engine+h*torque/Car.ENGINE_INERTIA)
	var shaft: float = (omega[0]+omega[1])*0.5*ratio
	var inv := 1.0/Car.ENGINE_INERTIA + ratio*ratio/(2*Car.WHEEL_INERTIA)
	var capacity := 155.0*smoothstep(0.15,1.0,clutch)
	transferred = clampf((engine-shaft)/(h*inv),-capacity,capacity) if gear != 0 else 0.0
	engine = maxf(0,engine-h*transferred/Car.ENGINE_INERTIA)
	if rpm < 420:
		running = false
	elif starter and rpm > 640:
		running = true
	return transferred*ratio*0.5

func step(dt: float, gas: float, brake: float, steering: float, pedal := 0.0, starter := false, hand := false) -> void:
	var count := maxi(1,ceili(dt*240.0-0.0001))
	for n in count:
		substep(dt/count,gas,brake,steering,pedal,starter,hand)

func substep(h: float, gas: float, brake: float, steering: float, pedal: float, starter: bool, hand: bool) -> void:
	var drive := powertrain(h,gas,pedal,starter)
	var limit := minf(0.54,atan(28.0/maxf(speed*speed,1.0)))
	rack = move_toward(rack,steering*limit,h*(1.5 if steering == 0 else 1.0))
	var fx := -0.4*speed*absf(speed)-Car.MASS*G*sin(grade)
	var fy := 0.0
	var fz := -Car.MASS*G*cos(grade)
	var mz := 0.0
	var mp := 0.0
	var mr := 0.0
	for i in 4:
		var road := 0.0
		if bumps:
			var distance: float = -position.z+x[i]*cos(yaw)-y[i]*sin(yaw)
			var phase := fposmod(distance,600.0)-240.0
			if absf(phase)<1.2:
				road = 0.022*(1.0+cos(PI*phase/1.2))
		var travel: float = road-heave-x[i]*pitch-y[i]*roll
		var rate: float = (travel-compression[i])/h
		compression[i] = travel
		var static_load := Car.MASS*G*cos(grade)*0.5*(1.0-Car.FRONT/Car.WHEELBASE if i<2 else Car.FRONT/Car.WHEELBASE)
		normal[i] = clampf(static_load+travel*24500+rate*(1850 if rate>0 else 2450)-y[i]*roll*4200,0,12500)
		fz += normal[i]
		mp += x[i]*normal[i]
		mr += y[i]*normal[i]
		steer[i] = atan(tan(rack)/(1.0-y[i]*tan(rack)/Car.WHEELBASE)) if i<2 else 0.0
		var c := cos(steer[i])
		var s := sin(steer[i])
		var u: float = speed-yaw_rate*y[i]
		var v: float = lateral+yaw_rate*x[i]
		var longitudinal := c*u+s*v
		var sideways := -s*u+c*v
		var braking := brake*(1020.0 if i<2 else 485.0)
		if hand and i>=2:
			braking += 1150
		if i<2:
			omega[i] += h*drive/Car.WHEEL_INERTIA
		omega[i] = move_toward(omega[i],0,h*(braking+0.013*normal[i]*Car.RADIUS)/Car.WHEEL_INERTIA)
		var delta: float = omega[i]*Car.RADIUS-longitudinal
		slip[i] = delta/maxf(absf(longitudinal),2.0)
		# Bound longitudinal relaxation by the impulse required to remove relative velocity.
		var stiffness := minf(35000.0/maxf(absf(longitudinal),2),1.0/(h*(Car.RADIUS**2/Car.WHEEL_INERTIA+4.0/Car.MASS)))
		var corner := -37000.0*atan2(sideways,maxf(absf(longitudinal),3.0))
		var capacity: float = grip*float(m7_tyre_factors[i])*normal[i]*clampf(1.08-normal[i]/30000,0.80,1.05)
		var force := Vector2(delta*stiffness,corner).limit_length(capacity)
		omega[i] -= h*force.x*Car.RADIUS/Car.WHEEL_INERTIA
		var forward := c*force.x-s*force.y
		var left := s*force.x+c*force.y
		fx += forward
		fy += left
		mz += x[i]*left-y[i]*forward
		mp += Car.HEIGHT*forward
		mr += Car.HEIGHT*left
	vz += h*fz/Car.MASS
	heave += h*vz
	pitch_rate += h*mp/1350
	roll_rate += h*mr/440
	pitch += h*pitch_rate
	roll += h*roll_rate
	yaw_rate += h*mz/1250
	var velocity := Vector2(speed+h*fx/Car.MASS,lateral+h*fy/Car.MASS).rotated(-yaw_rate*h)
	speed = velocity.x
	lateral = velocity.y
	yaw += yaw_rate*h
	position += Vector3(-lateral,0,-speed).rotated(Vector3.UP,yaw)*h
