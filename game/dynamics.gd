extends RefCounted
const Fleet = preload("res://m9_vehicles.gd")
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
var x := [0.0,0.0,0.0,0.0]
var y := [0.0,0.0,0.0,0.0]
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

# Cache typed calibration fields once, not dictionary lookups at 240 Hz.
var vehicle_id := Fleet.DEFAULT
var four_wheel := false
var _selectable_four := false
var ratios: Array
var _torque_rpm: Array
var _torque_nm: Array
var mass: float
var wheelbase: float
var front: float
var wheel_radius: float
var cg_height: float
var wheel_inertia: float
var engine_inertia: float
var final_drive: float
var redline: float
var clutch_capacity: float
var aero_drag: float
var steering_lock: float
var steering_speed_factor: float
var rack_rate: float
var spring_rate: float
var bump_damping: float
var rebound_damping: float
var antiroll: float
var load_cap: float
var front_brake: float
var rear_brake: float
var hand_torque: float
var corner_stiffness: float
var pitch_inertia: float
var roll_inertia: float
var yaw_inertia: float

func _init() -> void:
	configure_vehicle(Fleet.DEFAULT)

## Call on a freshly allocated chassis (or at rest), never to hot-swap a moving car.
func configure_vehicle(id: String) -> bool:
	if not Fleet.IDS.has(id) or absf(speed) > 0.15 or absf(lateral) > 0.15:
		return false
	var p := Fleet.profile(id)
	vehicle_id = id
	_selectable_four = p.drive == "2H/4H"
	four_wheel = false
	ratios = p.ratios
	_torque_rpm = p.rpm
	_torque_nm = p.nm
	mass = p["mass"]
	wheelbase = p["wheelbase"]
	front = p["front"]
	wheel_radius = p["radius"]
	cg_height = p["cg_height"]
	wheel_inertia = p["wheel_inertia"]
	engine_inertia = p["engine_inertia"]
	final_drive = p["final"]
	redline = p["redline"]
	clutch_capacity = p["clutch_nm"]
	aero_drag = p["drag"]
	steering_lock = p["steer_rad"]
	steering_speed_factor = p["highspeed_steer"]
	rack_rate = p["steer_rate"]
	spring_rate = p["spring"]
	bump_damping = p["bump"]
	rebound_damping = p["rebound"]
	antiroll = p["antiroll"]
	load_cap = p["load_cap"]
	front_brake = p["brake_front"]
	rear_brake = p["brake_rear"]
	hand_torque = p["handbrake"]
	corner_stiffness = p["corner_stiff"]
	pitch_inertia = p["pitch_i"]
	roll_inertia = p["roll_i"]
	yaw_inertia = p["yaw_i"]
	x = [front, front, front-wheelbase, front-wheelbase]
	var halftrack: float = p.track * 0.5
	y = [halftrack, -halftrack, halftrack, -halftrack]
	return true

## Satpura's transfer case. 2H drives the rear, 4H both axles; a stationary
## interlock avoids changing the driven inertia under a moving car.
func set_four_wheel(on: bool) -> bool:
	if not _selectable_four or absf(speed) > 0.15 or absf(lateral) > 0.15:
		return false
	four_wheel = on
	return true

func driven_wheel(index: int) -> bool:
	if index < 0 or index > 3:
		return false
	return index < 2 if not _selectable_four else (index >= 2 or four_wheel)

func engine_torque(revs: float) -> float:
	for i in range(1, _torque_rpm.size()):
		if revs <= _torque_rpm[i]:
			return lerpf(_torque_nm[i-1], _torque_nm[i], inverse_lerp(_torque_rpm[i-1], _torque_rpm[i], revs))
	return 0.0

func select(next: int) -> bool:
	if next < -1 or next > ratios.size()-2 or (not assist and clutch > 0.1):
		return false
	if next*speed < -0.6:
		return false
	gear = next
	return true

func powertrain(h: float, gas: float, pedal: float, starter: bool) -> float:
	throttle = move_toward(throttle,gas,4.0*h)
	var ratio: float = ratios[gear+1]*final_drive
	var target := 1.0-pedal
	if assist:
		target *= clampf((rpm-850.0)/750.0,0.0,1.0) if absf(speed*ratio/wheel_radius) < 105.0 else 1.0
		if gas == 0.0 and absf(speed*ratio/wheel_radius) < 95.0:
			target = 0.0
	clutch = move_toward(clutch,target,h*(7.0 if target < clutch else 1.8))
	var torque := -9.0-0.031*engine
	if running and rpm < redline:
		var governor := clampf((940.0-rpm)/250.0,0,0.7)
		torque += engine_torque(rpm)*maxf(governor,throttle)*m7_engine_factor
	if starter and not running:
		torque += 48.0
	engine = maxf(0,engine+h*torque/engine_inertia)
	# Simple open axle differentials; in 4H distribute input equally among
	# four wheels. No low-range, differential lock or extra grip is assumed.
	var share := 0.25 if four_wheel else 0.5
	var mean_omega: float = (omega[0]+omega[1])*0.5
	if _selectable_four:
		mean_omega = ((omega[0]+omega[1]+omega[2]+omega[3])*0.25 if four_wheel else (omega[2]+omega[3])*0.5)
	var shaft := mean_omega*ratio
	var driven_count := 4.0 if four_wheel else 2.0
	var inv := 1.0/engine_inertia + ratio*ratio/(driven_count*wheel_inertia)
	var capacity := clutch_capacity*smoothstep(0.15,1.0,clutch)
	transferred = clampf((engine-shaft)/(h*inv),-capacity,capacity) if gear != 0 else 0.0
	engine = maxf(0,engine-h*transferred/engine_inertia)
	if rpm < 420:
		running = false
	elif starter and rpm > 640:
		running = true
	return transferred*ratio*share

func step(dt: float, gas: float, brake: float, steering: float, pedal := 0.0, starter := false, hand := false) -> void:
	var count := maxi(1,ceili(dt*240.0-0.0001))
	for n in count:
		substep(dt/count,gas,brake,steering,pedal,starter,hand)

func substep(h: float, gas: float, brake: float, steering: float, pedal: float, starter: bool, hand: bool) -> void:
	var drive := powertrain(h,gas,pedal,starter)
	var limit := minf(steering_lock,atan(steering_speed_factor/maxf(speed*speed,1.0)))
	rack = move_toward(rack,steering*limit,h*rack_rate*(1.5 if steering == 0 else 1.0))
	var fx := -aero_drag*speed*absf(speed)-mass*G*sin(grade)
	var fy := 0.0
	var fz := -mass*G*cos(grade)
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
		var static_load := mass*G*cos(grade)*0.5*(1.0-front/wheelbase if i<2 else front/wheelbase)
		normal[i] = clampf(static_load+travel*spring_rate+rate*(bump_damping if rate>0 else rebound_damping)-y[i]*roll*antiroll,0,load_cap)
		fz += normal[i]
		mp += x[i]*normal[i]
		mr += y[i]*normal[i]
		steer[i] = atan(tan(rack)/(1.0-y[i]*tan(rack)/wheelbase)) if i<2 else 0.0
		var c := cos(steer[i])
		var s := sin(steer[i])
		var u: float = speed-yaw_rate*y[i]
		var v: float = lateral+yaw_rate*x[i]
		var longitudinal := c*u+s*v
		var sideways := -s*u+c*v
		var braking := brake*(front_brake if i<2 else rear_brake)
		if hand and i>=2:
			braking += hand_torque
		if driven_wheel(i):
			omega[i] += h*drive/wheel_inertia
		omega[i] = move_toward(omega[i],0,h*(braking+0.013*normal[i]*wheel_radius)/wheel_inertia)
		var delta: float = omega[i]*wheel_radius-longitudinal
		slip[i] = delta/maxf(absf(longitudinal),2.0)
		# Bound longitudinal relaxation by the impulse required to remove relative velocity.
		var stiffness := minf(35000.0/maxf(absf(longitudinal),2),1.0/(h*(wheel_radius**2/wheel_inertia+4.0/mass)))
		var corner := -corner_stiffness*atan2(sideways,maxf(absf(longitudinal),3.0))
		var capacity: float = grip*float(m7_tyre_factors[i])*normal[i]*clampf(1.08-normal[i]/30000,0.80,1.05)
		var force := Vector2(delta*stiffness,corner).limit_length(capacity)
		omega[i] -= h*force.x*wheel_radius/wheel_inertia
		var forward := c*force.x-s*force.y
		var left := s*force.x+c*force.y
		fx += forward
		fy += left
		mz += x[i]*left-y[i]*forward
		mp += cg_height*forward
		mr += cg_height*left
	vz += h*fz/mass
	heave += h*vz
	pitch_rate += h*mp/pitch_inertia
	roll_rate += h*mr/roll_inertia
	pitch += h*pitch_rate
	roll += h*roll_rate
	yaw_rate += h*mz/yaw_inertia
	var velocity := Vector2(speed+h*fx/mass,lateral+h*fy/mass).rotated(-yaw_rate*h)
	speed = velocity.x
	lateral = velocity.y
	yaw += yaw_rate*h
	position += Vector3(-lateral,0,-speed).rotated(Vector3.UP,yaw)*h
