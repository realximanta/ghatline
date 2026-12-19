extends SceneTree
const Tyres = preload("res://m7_tyres.gd")
const ROLL := [0.0, 0.0, 0.0, 0.0]
var failures := 0
var checks := 0

func check_case(label: String, success: bool) -> void:
	checks += 1
	if not success:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)

func _initialize() -> void:
	var a := Tyres.new()
	var b := Tyres.new()
	check_case("fresh nominal pressure and neutral grip/power", a.pressure_kpa == [220.0,220.0,220.0,220.0] and a.grip_modifier(3) == 1.0 and a.power_modifier() == 1.0)
	for n in 600:
		a.tick(1.0, 22.0, "Dry", ROLL, 12.0)
	check_case("13.2 km normal driving: no random failure", not a.punctured.has(true) and a.body_damage == 0.0)
	check_case("normal tyre wear small but nonzero; grip exactly M6 neutral", a.wear[0] > 0.0 and a.wear[0] < 0.001 and a.grip_modifier(0) == 1.0)
	check_case("shared temperature and pressure increase gently on asphalt", a.temperature_c[0] > 20.0 and a.pressure_kpa[0] > 220.0 and a.pressure_kpa[0] < 235.0)
	var worn := a.wear.duplicate()
	var warm := a.pressure_kpa[0]
	a.tick(600.0, 0.0, "Dry", ROLL, 8.0)
	check_case("parked tyres cool without accumulating tread wear", a.wear == worn and a.pressure_kpa[0] < warm)
	a.repair()
	a.tick(30.0, -12.0, "Gravel", [0.8,0.0,0.0,0.0], 20.0)
	b.tick(30.0, 12.0, "Dry", ROLL, 20.0)
	check_case("slipping tyre heats and wears faster than its neighbour", a.wear[0] > a.wear[1] and a.temperature_c[0] > a.temperature_c[1])
	check_case("reversing on abrasive gravel still wears the tyres", a.wear[1] > b.wear[1])
	check_case("small bump does not count as a collision failure", not a.impact(0,3.0) and a.body_damage == 0.0)
	check_case("moderate impact harms contacted corner only, no puncture", a.impact(1,6.0) and a.suspension_damage[1] > 0.0 and a.suspension_damage[0] == 0.0 and not a.punctured.has(true))
	check_case("non-finite and invalid contact ignored", not a.impact(-1,20.0) and not a.impact(4,30.0) and not a.impact(0,NAN))
	check_case("severe impact punctures only the contacted tyre", a.impact(2,14.0) and a.punctured == [false,false,true,false] and a.power_modifier() < 1.0)
	check_case("distinct instances have isolated condition", not b.punctured.has(true) and b.body_damage == 0.0)
	var pre := a.pressure_kpa[2]
	a.tick(1.0, 0.0, "Dry", ROLL, 20.0)
	check_case("puncture leaks progressively, not instantly", a.pressure_kpa[2] < pre and a.pressure_kpa[2] > 170.0)
	a.tick(60.0, 0.0, "Dry", ROLL, 20.0)
	check_case("flat stays bounded, directional grip loss", a.pressure_kpa[2] == 0.0 and a.grip_modifier(2) < 0.5 and a.grip_modifier(0) == 1.0)
	check_case("HUD identifies actual puncture corner", "RL" in a.summary() and "PUNCTURE" in a.summary())
	check_case("repeated hazard event idempotent", not a.puncture(2) and a.puncture(0) and not a.puncture(7))
	a.repair()
	b.repair()
	check_case("service restores nominal handling and all four corners", a.pressure_kpa == [220.0,220.0,220.0,220.0] and a.wear == [0.0,0.0,0.0,0.0] and not a.punctured.has(true) and a.suspension_damage == [0.0,0.0,0.0,0.0] and a.grip_modifier(2) == 1.0 and a.power_modifier() == 1.0)
	a.puncture(1)
	b.puncture(1)
	for n in 600:
		a.tick(1.0/60.0, 12.0, "Dry", ROLL, 10.0)
	for n in 300:
		b.tick(1.0/30.0, 12.0, "Dry", ROLL, 10.0)
	check_case("leak and thermal response independent of tick frequency", absf(a.pressure_kpa[1] - b.pressure_kpa[1]) < 0.0001 and absf(a.temperature_c[1] - b.temperature_c[1]) < 0.0001)
	var prior := a.pressure_kpa.duplicate()
	a.tick(-1.0, 4.0, "Dry", ROLL, 18.0)
	a.tick(NAN, 4.0, "Dry", ROLL, 18.0)
	check_case("invalid time cannot inflate a leaking tyre", a.pressure_kpa == prior)
	print("M7 tyres: %d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
