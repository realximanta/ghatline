extends SceneTree
const Plant = preload("res://m7_powertrain.gd")
var checks := 0
var failed := 0

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func drive(plant, seconds: int, revs: float, pedal: float, velocity: float, ambient: float) -> void:
	for _tick in seconds * 10:
		plant.step(0.1, true, revs, pedal, velocity, ambient)

func _initialize() -> void:
	var unit := Plant.new()
	verify(unit.can_start() and unit.torque_factor() == 1.0, "Healthy cold start and no torque penalty")
	var fresh_soc := unit.battery_soc
	verify(unit.consume_start() and unit.battery_soc < fresh_soc, "One accepted crank uses charge")
	unit.battery_soc = Plant.START_RESERVE - 0.01
	var weak_soc := unit.battery_soc
	verify(not unit.consume_start() and unit.battery_soc == weak_soc, "Weak battery refuses crank")
	unit.step(60.0, false, 0.0, 0.0, 0.0, 20.0)
	verify(unit.battery_soc == weak_soc and unit.wear == 0.0 and unit.oil_condition == 1.0, "Parked and all switches off")
	unit.step(60.0, false, 0.0, 0.0, 0.0, 20.0, true)
	verify(unit.net_battery_amps < 0 and unit.battery_soc < weak_soc and unit.alternator_amps == 0.0, "Headlights discharge battery with stopped engine")
	unit.step(3600.0, false, 3000.0, 0.0, 0.0, 20.0, true)
	verify(unit.battery_soc == 0.0 and not unit.can_start() and not unit.alternator_charging, "No charge below zero or alternator from a stopped motor")
	unit.service()
	verify(unit.battery_soc == 1.0 and unit.can_start() and unit.consume_start(), "Workshop restores a stranded battery")
	unit.battery_soc = 0.40
	unit.step(10.0, true, 2200.0, 0.2, -10.0, 15.0, true, 4.0)
	verify(unit.battery_soc > 0.40 and unit.alternator_charging and unit.alternator_amps > 22.0, "Running alternator covers accessories and charges")
	unit.step(2.0, true, 800.0, 0.0, 0.0, 15.0, true, 10.0)
	verify(unit.net_battery_amps < 0.0 and not unit.alternator_charging, "High loads can exceed idle output")
	unit.step(100000.0, true, 2100.0, 0.25, 25.0, 15.0)
	verify(unit.wear <= 1.0 and unit.oil_condition >= 0.0 and unit.battery_soc == 1.0, "Upper/lower state bounds")
	var cruise := Plant.new()
	var hot := Plant.new()
	var windy := Plant.new()
	var cold := Plant.new()
	drive(cruise, 300, 2400.0, 0.25, 18.0, 15.0)
	drive(hot, 300, 6400.0, 1.0, 0.0, 32.0)
	drive(windy, 300, 6400.0, 1.0, 26.0, 32.0)
	drive(cold, 300, 6400.0, 1.0, 0.0, -8.0)
	verify(cruise.coolant_c > 75.0 and cruise.coolant_c < 100.0 and cruise.torque_factor() == 1.0, "Normal temperature and exact baseline torque")
	verify(hot.coolant_c > Plant.OVERHEAT_C and hot.torque_factor() < 0.9, "Sustained high-load overheat and torque derating")
	verify(windy.coolant_c < hot.coolant_c and cold.coolant_c < hot.coolant_c, "Weather and airflow independently cool engine")
	verify(hot.wear > cruise.wear and hot.oil_condition < cruise.oil_condition, "Thermal and RPM abuse accelerate wear")
	var old_oil := Plant.new()
	old_oil.oil_condition = 0.01
	var new_oil := Plant.new()
	drive(old_oil, 10, 2300.0, 0.3, 12.0, 10.0)
	drive(new_oil, 10, 2300.0, 0.3, 12.0, 10.0)
	verify(old_oil.wear > new_oil.wear, "Spent oil increases mechanical wear")
	var hot_c := hot.coolant_c
	var hot_wear := hot.wear
	hot.step(300.0, false, 0.0, 0.0, 0.0, 12.0)
	verify(hot.coolant_c < hot_c and hot.coolant_c > 12.0 and hot.wear == hot_wear, "Shutdown cools without accumulating wear")
	hot.wear = 1.0
	verify(hot.torque_factor() < 0.7, "Heavy wear independently reduces torque")
	var before_service_c := hot.coolant_c
	hot.service()
	verify(hot.wear == 0 and hot.oil_condition == 1 and hot.coolant_c == before_service_c and hot.torque_factor() == 1.0, "Service repairs wear and oil, not instantaneous cooling")
	var split_a := Plant.new()
	var split_b := Plant.new()
	drive(split_a, 60, 2100.0, 0.25, 15.0, 18.0)
	for _tick in 3600:
		split_b.step(1.0/60.0, true, 2100.0, 0.25, 15.0, 18.0)
	verify(absf(split_a.coolant_c - split_b.coolant_c) < 0.01 and absf(split_a.battery_soc - split_b.battery_soc) < 0.0001 and absf(split_a.wear - split_b.wear) < 0.000001, "60 Hz and 10 Hz agree")
	var good_c := split_a.coolant_c
	split_a.step(0, true, 3000, 1, 30, 40)
	split_a.step(1, true, NAN, 1, 30, 40)
	verify(split_a.coolant_c == good_c, "Paused and invalid steps do nothing")
	print("M7_POWERTRAIN: ", checks - failed, "/", checks, " checks passed")
	quit(1 if failed else 0)
