extends RefCounted
## Val Sera learner circuit. All tests of progress use the game's live car,
## authored road coordinates and signal clock. No separate moving target,
## cutscene, control binding, economy or force applied to the car.
const Alps = preload("res://alps.gd")
const Lines = preload("res://junctions.gd")
const Layout = preload("res://junction_layout.gd")
const Limits = preload("res://speed_limits.gd")
const Law = preload("res://enforcement.gd")
const LAUNCH_SPEED := 15.0 / 3.6
const BRAKE_FROM := 30.0
const BRAKE_TO := 60.0

var lesson := 0
var complete := false
var failed := false
var reason := ""
var _active := false
var _first := true
var _previous := Vector3.ZERO
var _moved_off := false
var _braked := false
var _drove := 0.0
var _dwell := 0.0
var _over := 0.0
var _turned := false
var _entered := false
var _side_distance := 0.0
var _stop_ok := false
var _crossed := false
var _last_station := 0.0

func start() -> void:
	lesson = 0
	complete = false
	failed = false
	reason = ""
	_active = true
	_first = true
	_moved_off = false
	_braked = false
	_drove = 0.0
	_dwell = 0.0
	_over = 0.0
	_turned = false
	_entered = false
	_side_distance = 0.0
	_stop_ok = false
	_crossed = false
	_last_station = 0.0

func _fail(why: String) -> bool:
	failed = true
	reason = why
	return false

## True ONCE, when graduating by rejoining after the actual roadside STOP.
## previous/current are consecutive solver samples; speed is signed m/s;
## throttle, brake and steering are the actual applied axes. No money is awarded here.
func step(dt:float, previous:Vector3, current:Vector3, speed_mps:float, running:bool,
		gear:int, throttle:float, brake:float, steer:float, traffic_clock:float,
		on_foot:bool=false) -> bool:
	if not _active or failed or complete:
		return false
	if not previous.is_finite() or not current.is_finite() or not is_finite(dt) or dt<=0.0 or dt>0.25 or not is_finite(speed_mps) or not is_finite(traffic_clock) or not is_finite(throttle) or not is_finite(brake) or not is_finite(steer):
		return _fail("Interrupted driving sample. Restart the course.")
	if on_foot:
		return _fail("Complete the course from the driver's seat.")
	var prev_s := Alps.station(previous)
	var raw_s := Alps.station(current)
	var s := Lines.signed_station_delta(raw_s,0.0)
	var x := Alps.offset_at(current,raw_s)
	var prev_x := Alps.offset_at(previous,prev_s)
	var delta := Vector2(previous.x-current.x,previous.z-current.z).length()
	if _first:
		if absf(Lines.signed_station_delta(prev_s,0.0))>8.0 or absf(prev_x)>4.7:
			return _fail("Start at the Val Sera training approach.")
		_first = false
	elif Vector2(previous.x-_previous.x,previous.z-_previous.z).length()>0.35:
		return _fail("The car was repositioned. Restart the course.")
	_previous = current
	_last_station = s
	if delta>maxf(2.0,absf(speed_mps)*dt*2.0+0.8):
		return _fail("The car was repositioned. Restart the course.")
	if s < -16.0 or s > Layout.STOP_S+10.0:
		return _fail("You left the training route.")
	if absf(x)>4.75 and not Layout.blocks(raw_s,x,0.65):
		return _fail("Stay on the training road; do not cut across the verge.")
	var kmh := absf(speed_mps)*3.6
	var limit := Limits.speed_limit(raw_s)
	_over = _over+dt if kmh>limit+3.0 else 0.0
	if _over>=1.0:
		return _fail("Above the posted %d km/h limit." % limit)

	if lesson==0:
		if running and gear>0 and speed_mps>0.25 and throttle>0.05:
			_drove += delta
		if running and gear>0 and speed_mps>=LAUNCH_SPEED and _drove>=4.0:
			_moved_off = true
		if _moved_off and running and brake>=0.15 and speed_mps>0.6:
			_braked = true
		if _braked and running and brake>=0.15 and absf(speed_mps)<=0.35 and s>=BRAKE_FROM and s<=BRAKE_TO:
			_dwell += dt
			if _dwell>=0.45:
				lesson = 1
				_dwell = 0
		else:
			_dwell = 0
		if s>BRAKE_TO+0.3:
			return _fail("Missed the practice stop. Brake between stations 30 and 60 m.")
		return false

	# Match the game's actual approach directions and fractional intersection
	# crossing time. A red light stops the exercise even with monetary fines off.
	if lesson==1 and Lines.signed_station_delta(prev_s,0.0)<Layout.MAIN_PLUS and s>=Layout.MAIN_PLUS:
		var line_t := clampf((Layout.MAIN_PLUS-Lines.signed_station_delta(prev_s,0.0))/maxf(0.0001,Lines.signed_station_delta(raw_s,prev_s)),0.0,1.0)
		var line_x := lerpf(prev_x,x,line_t)
		if line_x < -0.08 or line_x > 4.65:
			return _fail("Use the marked right-hand approach to the Larch signal.")
	var approaches := Lines.player_approaches(previous,current)
	for line: Dictionary in approaches:
		if line.id=="larch_main_up" and line.crossed and line.lateral_ok:
			var frac := clampf(float(line.before)/maxf(0.00001,float(line.before)-float(line.after)),0.0,1.0)
			if Lines.signal_phase(traffic_clock-dt*(1.0-frac))=="red":
				return _fail("You crossed the Larch signal on red.")
	if lesson==1:
		# Enter the real signal-controlled mouth, then follow it around to
		# the long side-road segment. A wheel input on the main road is not enough.
		if absf(s-Layout.SIGNAL_S)<=Layout.HALF+0.5 and x>=5.0 and x>prev_x and absf(steer)>0.04 and running and speed_mps>0.2:
			_turned = true
		if _turned and absf(s-Layout.SIGNAL_S)<=Layout.HALF+0.5 and x>=Layout.SIDE_X-Layout.HALF:
			_entered = true
		if _entered and s>Layout.SIGNAL_S and absf(x-Layout.SIDE_X)<=Layout.HALF+0.2 and running and speed_mps>0.2:
			_side_distance += maxf(0.0,Lines.signed_station_delta(raw_s,prev_s))
			if _side_distance>=8.0 and s>Layout.SIGNAL_S+6.0:
				lesson = 2
		if s>Layout.SIGNAL_S+13.0 and not _entered:
			return _fail("Missed the right turn into Larch village lane.")
		return false

	var near_stop := false
	for line: Dictionary in approaches:
		if line.id!="larch_stop" or not line.lateral_ok:
			continue
		if float(line.after)>=0.0 and float(line.after)<=Law.STOP_NEAR_M:
			near_stop = true
			if kmh<=Law.STOP_MAX_KMH and brake>=0.15:
				_dwell += dt
				if _dwell+0.000001>=Law.STOP_DWELL:
					_stop_ok = true
			else:
				_dwell = 0.0
		if line.crossed:
			if not _stop_ok:
				return _fail("Rolling STOP: hold the brake before the white line.")
			_crossed = true
	if not near_stop:
		_dwell = 0.0
	if not _crossed and x>Layout.SIDE_LINE_X+Law.STOP_NEAR_M+1.0:
		_stop_ok = false
	if _crossed and x>=-0.2 and x<=4.65 and absf(s-Layout.STOP_S)<=Layout.HALF+1.2 and running and speed_mps>0.2:
		complete = true
		lesson = 3
		return true
	if not _crossed and x<Layout.SIDE_LINE_X-0.5 and absf(s-Layout.STOP_S)<Layout.HALF+1.0:
		return _fail("Use the marked STOP lane before turning onto the main road.")
	return false

func hud_text() -> String:
	if failed:
		return "School • Press R to retry | "+reason
	if complete:
		return "School passed • 3/3 | Controlled start, village turn and STOP."
	if lesson==0:
		if not _moved_off:
			return "School 1/3 • Start the engine, select first and reach 15 km/h."
		return "School 1/3 • Brake to a full stop at 30–60 m. Station: %d m." % roundi(_last_station)
	if lesson==1:
		return "School 2/3 • Obey the light and 30 limit. Turn right at 120 m, then left along village lane."
	if _stop_ok:
		return "School 3/3 • Stop complete. Cross the line slowly and rejoin the main road."
	return "School 3/3 • At the end of village lane (260 m), turn left. Hold brake just before STOP."
