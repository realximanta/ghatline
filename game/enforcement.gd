extends RefCounted
## M5 deterministic, session-local simulator rules, not a real-world fine schedule.
## Units: km/h, metres, seconds, game credits. Advance only while actively driving.
## Input line semantics: signed upstream distance, true at a forward lane crossing.
## The previous/next points passed to junction detection must NOT span recoveries.

const OVERSPEED_MARGIN := 3.0
const REARM_MARGIN := 1.0
const WARNING_SECONDS := 0.75
const CITATION_SECONDS := 4.0
const REARM_SECONDS := 2.0
const STOP_DWELL := 0.75
const STOP_MAX_KMH := 1.8
const STOP_NEAR_M := 7.0
const HISTORY_SIZE := 12

var enabled := true:
	set(value):
		if enabled != value:
			enabled = value
			reset_transient()

var total_fines := 0
var violation_count := 0
var last_event: Dictionary = {}
var recent_events: Array[Dictionary] = []
var feedback := ""
var _feedback_left := 0.0
var _speed_time := 0.0
var _legal_time := 0.0
var _speed_latched := false
var _warned := false
var _old_limit := 0.0
var _clock := 0.0
var _line_states: Dictionary = {}
var _seen: Dictionary = {}

## Recovery/teleport/resume: forget approach and speeding history, but keep the ledger.
func reset_transient() -> void:
	_speed_time = 0.0
	_legal_time = 0.0
	_speed_latched = false
	_warned = false
	_old_limit = 0.0
	_line_states.clear()
	_seen.clear()
	_feedback_left = 0.0
	feedback = ""

## Begin a genuinely new driving session.
func reset() -> void:
	reset_transient()
	_clock = 0.0
	total_fines = 0
	violation_count = 0
	last_event = {}
	recent_events.clear()

func _notice(message: String, seconds: float) -> void:
	feedback = message
	_feedback_left = seconds

func _fine(kind: String, detail: String, credits: int, location: String, speed: float, limit: float) -> void:
	total_fines += credits
	violation_count += 1
	last_event = {"kind":kind, "id":location, "amount":credits, "speed_kmh":speed,
		"limit_kmh":limit, "time_s":_clock, "total":total_fines, "detail":detail}
	recent_events.append(last_event)
	if recent_events.size() > HISTORY_SIZE:
		recent_events.pop_front()
	_notice("%s | Fine: %d credits" % [detail, credits], 5.0)

func _check_speed(dt: float, speed: float, limit: float) -> void:
	# Give the driver the full grace period on a change of posted limit.
	# Changing zones alone must not re-arm a fine for continuous speeding.
	if not is_equal_approx(limit, _old_limit):
		_speed_time = 0.0
		_warned = false
		_legal_time = 0.0
		_old_limit = limit
	if limit <= 0.0:
		_speed_time = 0.0
		_warned = false
		return
	if speed > limit + OVERSPEED_MARGIN:
		_legal_time = 0.0
		if _speed_latched:
			return
		_speed_time += dt
		if _speed_time + 0.000001 >= CITATION_SECONDS:
			_speed_latched = true
			var amount := 80 if speed - limit < 20.0 else 160
			_fine("speeding", "Speeding: %d in a %d km/h zone" % [roundi(speed), roundi(limit)], amount, "", speed, limit)
		elif not _warned and _speed_time + 0.000001 >= WARNING_SECONDS:
			_warned = true
			_notice("Slow down: posted limit %d km/h" % roundi(limit), 2.5)
		return
	_speed_time = 0.0
	_warned = false
	if speed <= limit + REARM_MARGIN:
		_legal_time += dt
		if _legal_time + 0.000001 >= REARM_SECONDS:
			_speed_latched = false
	else:
		_legal_time = 0.0

## phase_lookup(t, side) -> "green"/"amber"/"red"; absent data fails open.
## yield_conflicts[id] is true ONLY if live priority traffic would be obstructed.
func step(dt: float, speed_kmh: float, limit_kmh: float, approaches: Array = [],
		world_time: float = 0.0, phase_lookup: Callable = Callable(), yield_conflicts: Dictionary = {}) -> void:
	if not enabled or not is_finite(dt) or dt <= 0.0 or not is_finite(speed_kmh) or not is_finite(limit_kmh):
		return
	var speed := absf(speed_kmh)
	_clock += dt
	_feedback_left = maxf(0.0, _feedback_left - dt)
	if _feedback_left <= 0.0:
		feedback = ""
	_check_speed(dt, speed, limit_kmh)
	_seen.clear()
	for value: Variant in approaches:
		if not value is Dictionary:
			continue
		var line: Dictionary = value
		var id := String(line.get("id", ""))
		if id.is_empty() or not bool(line.get("lateral_ok", false)):
			continue
		if not line.has("before") or not line.has("after"):
			continue
		var before := float(line.before)
		var after := float(line.after)
		if not is_finite(before) or not is_finite(after) or absf(before-after) > 15.0:
			_line_states.erase(id)
			continue
		_seen[id] = true
		var state: Dictionary = _line_states.get(id, {"dwell":0.0, "stopped":false, "passed":false})
		var kind := String(line.get("kind", ""))
		if after > STOP_NEAR_M + 1.0:
			state.dwell = 0.0
			state.stopped = false
			state.passed = false
		if kind == "stop" and after >= 0.0 and after <= STOP_NEAR_M:
			if speed <= STOP_MAX_KMH:
				state.dwell = float(state.dwell) + dt
				if float(state.dwell) + 0.000001 >= STOP_DWELL:
					state.stopped = true
			else:
				state.dwell = 0.0
		if bool(line.get("crossed", false)) and before > 0.0 and after <= 0.0 and not bool(state.passed):
			state.passed = true
			match kind:
				"stop":
					if not bool(state.stopped):
						_fine("stop", "Missed stop sign", 100, id, speed, limit_kmh)
				"signal_main", "signal_side":
					if phase_lookup.is_valid() and is_finite(world_time):
						var fraction := clampf(before / (before - after), 0.0, 1.0)
						var cross_time := world_time - dt * (1.0 - fraction)
						if String(phase_lookup.call(cross_time, bool(line.get("side", kind == "signal_side")))) == "red":
							_fine("red_signal", "Crossed red light", 150, id, speed, limit_kmh)
				"yield":
					if bool(yield_conflicts.get(id, false)):
						_fine("yield", "Failed to yield to traffic", 100, id, speed, limit_kmh)
		_line_states[id] = state
	# Crossing occupancy is bounded and is lost when leaving the approach or its lane.
	for id: Variant in _line_states.keys():
		if not _seen.has(id):
			_line_states.erase(id)
