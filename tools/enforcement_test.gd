extends SceneTree
const E = preload("res://enforcement.gd")

var errors: PackedStringArray = []
var assertions := 0

func expect(b: bool, name_: String) -> void:
	assertions += 1
	if not b:
		errors.append(name_)

func drive(e: RefCounted, seconds: float, speed: float, limit: float, lines: Array = [], rate: int = 60) -> void:
	for i in roundi(seconds * float(rate)):
		e.step(1.0 / float(rate), speed, limit, lines)

func marker(kind: String, before: float, after: float, in_lane := true, side := false) -> Dictionary:
	return {"id":"test-line", "kind":kind, "before":before, "after":after,
		"lateral_ok":in_lane, "crossed":before > 0.0 and after <= 0.0, "side":side}

func phases(t: float, side: bool) -> String:
	if side:
		return "amber"
	return "green" if t < 10.0 else "red"

func _initialize() -> void:
	var e := E.new()
	drive(e, 2.0, 56.0, 50.0)
	expect(e.feedback.contains("Slow down") and e.violation_count == 0, "warning precedes charge")
	drive(e, 4.0, 56.0, 50.0)
	expect(e.total_fines == 80 and e.last_event.kind == "speeding", "one game fine")
	drive(e, 8.0, 91.0, 50.0)
	expect(e.violation_count == 1 and e.feedback == "", "long episode does not repeat; transient feedback expires")
	drive(e, 4.0, 90.0, 30.0)
	expect(e.violation_count == 1, "zone change cannot duplicate existing continuous offense")
	drive(e, 1.0, 30.0, 30.0)
	drive(e, 5.0, 60.0, 30.0)
	expect(e.violation_count == 1, "brief compliance does not re-arm")
	drive(e, 2.0, 31.0, 30.0)
	drive(e, 4.0, 70.0, 30.0, [], 30)
	expect(e.total_fines == 240 and e.violation_count == 2, "sustained compliance re-arms in elapsed seconds at 30Hz")
	e.reset_transient()
	expect(e.total_fines == 240 and e.feedback == "", "recovery keeps ledger but clears warnings")
	drive(e, 3.8, 61.0, 50.0)
	drive(e, 3.8, 61.0, 30.0)
	expect(e.violation_count == 2, "lower limit gives fresh grace")
	drive(e, 9.0, 130.0, 0.0)
	expect(e.violation_count == 2, "unregulated road does not fine")
	e.reset()
	expect(e.total_fines == 0 and e.recent_events.is_empty(), "new session resets ledger")
	drive(e, 10.0, 53.0, 50.0)
	expect(e.violation_count == 0, "boundary margin is not speeding")
	e.step(1.0/60.0, 19.0, 50.0, [marker("stop", 40.0, -2.0)])
	expect(e.violation_count == 0, "teleport cannot cross stop line")
	var stop := marker("stop", 0.1, -0.1)
	drive(e, 0.4, 0.0, 50.0, [marker("stop", 2.0, 2.0)])
	drive(e, 0.4, 5.0, 50.0, [marker("stop", 2.0, 2.0)])
	drive(e, 0.4, 0.0, 50.0, [marker("stop", 1.0, 1.0)])
	e.step(1.0/60.0, 7.0, 50.0, [stop, stop])
	expect(e.violation_count == 1 and e.last_event.kind == "stop", "rolling stop fined once; duplicate line ignored")
	e.step(1.0/60.0, 7.0, 50.0, [stop])
	expect(e.violation_count == 1, "overlapping frame no repeat")
	e.reset_transient()
	drive(e, 0.75, 0.0, 50.0, [marker("stop", 2.0, 2.0)])
	drive(e, 1.0, 3.0, 50.0, [marker("stop", 1.0, 1.0)])
	e.step(1.0/60.0, 7.0, 50.0, [stop])
	expect(e.violation_count == 1, "completed stop stays served when rolling up to line")
	e.reset_transient()
	e.step(1.0/60.0, 17.0, 50.0, [marker("signal_main", 0.1, -0.1)], 11.0, phases)
	expect(e.violation_count == 2 and e.last_event.kind == "red_signal", "red main signal fine")
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("signal_main", 0.1, -0.9)], 10.05, phases)
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("signal_side", 0.1, -0.9, true, true)], 20.0, phases)
	expect(e.violation_count == 2, "actual crossing time and amber both honoured")
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("signal_main", 0.1, -0.9)], 20.0)
	expect(e.violation_count == 2, "no signal data means no charge")
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("yield", 0.1, -0.1)], 20.0, phases, {})
	expect(e.violation_count == 2, "uncontested yield line is legal")
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("yield", 0.1, -0.1)], 20.0, phases, {"test-line":true})
	expect(e.violation_count == 3 and e.last_event.kind == "yield", "actual priority conflict is fined")
	e.reset_transient()
	e.step(0.1, 17.0, 50.0, [marker("stop", -0.1, 0.1), marker("stop", 0.1, -0.1, false)])
	expect(e.violation_count == 3, "wrong lane or wrong crossing direction cannot trigger")
	e.enabled = false
	drive(e, 6.0, 110.0, 30.0, [stop])
	expect(e.violation_count == 3 and e.feedback == "", "unrestricted free roam")
	e.enabled = true
	drive(e, 1.0, 110.0, 30.0)
	expect(e.violation_count == 3, "resuming enforcement does not collect a retroactive fine")
	var old_total := e.total_fines
	for i in 18:
		e.reset_transient()
		e.step(0.1, 13.0, 30.0, [stop])
	expect(e.recent_events.size() == 12 and e.total_fines == old_total + 1800, "bounded history preserves all totals")
	if errors.is_empty():
		print("Enforcement: %d checks passed" % assertions)
		quit(0)
	else:
		for problem in errors:
			push_error(problem)
		quit(1)
