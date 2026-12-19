extends RefCounted
## M7 deterministic tyre and impact condition, in FL/FR/RL/RR order.
## All calibration values below are gameplay values, not manufacturer data.
## Own this object for the driving session (not the recoverable vehicle pose).
const LABELS := ["FL", "FR", "RL", "RR"]
const COLD_KPA := 220.0  # Gauge pressure at the reference temperature of 20 C.
const ATM_KPA := 101.325
const TREAD_LIFE_M := 35000000.0
const PUNCTURE_LEAK_KPA_S := 5.5
var cold_pressure_kpa := COLD_KPA
var impact_factor := 1.0
var pressure_kpa: Array[float] = [COLD_KPA, COLD_KPA, COLD_KPA, COLD_KPA]
var wear: Array[float] = [0.0, 0.0, 0.0, 0.0] # Fraction of usable tread consumed.
var punctured: Array[bool] = [false, false, false, false]
var temperature_c: Array[float] = [20.0, 20.0, 20.0, 20.0]
var suspension_damage: Array[float] = [0.0, 0.0, 0.0, 0.0]
var body_damage := 0.0
# Air remaining relative to a full tyre. Separate from gauge to avoid compounding heat.
var _air: Array[float] = [1.0, 1.0, 1.0, 1.0]

func tick(dt: float, speed_mps: float, surface: String, slips: Array, ambient_c: float) -> void:
	if not is_finite(dt) or dt <= 0.0 or not is_finite(speed_mps) or not is_finite(ambient_c):
		return
	var speed := absf(speed_mps)
	var distance := speed * dt
	var abrasion := 1.0
	if surface.begins_with("Gravel"):
		abrasion = 1.65
	elif surface.begins_with("Grass") or surface.begins_with("Mud"):
		abrasion = 1.12
	for i in 4:
		var slip := 0.0
		if i < slips.size() and is_finite(float(slips[i])):
			slip = clampf(absf(float(slips[i])), 0.0, 2.0)
		# A stopped vehicle resting on the road neither wears nor heats the tyres.
		var moving := minf(speed / 3.0, 1.0)
		var target_c := clampf(ambient_c, -45.0, 55.0) + minf(30.0, speed * 0.75) + 28.0 * slip * moving
		var relaxation := 90.0 if target_c > temperature_c[i] else 180.0
		temperature_c[i] = lerpf(temperature_c[i], target_c, 1.0 - exp(-dt / relaxation))
		if punctured[i]:
			_air[i] = move_toward(_air[i], 0.0, PUNCTURE_LEAK_KPA_S * dt / cold_pressure_kpa)
		# Temperature compensation uses absolute pressure and Kelvin; a flat tyre
		# stays flat. This is a quasi-static approximation, not a gas-flow solver.
		var full_kpa := (cold_pressure_kpa + ATM_KPA) * (temperature_c[i] + 273.15) / 293.15 - ATM_KPA
		pressure_kpa[i] = maxf(0.0, _air[i] * full_kpa)
		var abuse := 1.0 + 7.0 * slip * slip + 7.0 * (1.0 - _air[i])
		wear[i] = minf(1.0, wear[i] + distance * abrasion * abuse / TREAD_LIFE_M)

## Explicit sharp contact, e.g. a marked rock. No per-frame random punctures.
func puncture(wheel_index: int) -> bool:
	if wheel_index < 0 or wheel_index >= 4 or punctured[wheel_index]:
		return false
	punctured[wheel_index] = true
	return true

## Call once per new collision using absorbed normal speed, NOT cruising speed.
## Runtime supplies the wheel nearest the contact. Returns false for harmless taps.
func impact(wheel_index: int, normal_speed_mps: float) -> bool:
	if wheel_index < 0 or wheel_index >= 4 or not is_finite(normal_speed_mps) or normal_speed_mps <= 3.0:
		return false
	var severity := minf(1.0, (normal_speed_mps - 3.0) / 17.0 * impact_factor)
	body_damage = minf(1.0, body_damage + 0.55 * severity)
	suspension_damage[wheel_index] = minf(1.0, suspension_damage[wheel_index] + 0.75 * severity)
	if normal_speed_mps >= 12.0 - 3.0 * wear[wheel_index]:
		puncture(wheel_index)
	return true

## Multiplies the existing per-wheel friction budget; never substitute for surface wetness.
func grip_modifier(wheel_index: int) -> float:
	if wheel_index < 0 or wheel_index >= 4:
		return 1.0
	# A broad healthy pressure/tread range intentionally leaves M0-M6 handling exact.
	var under := 1.0 - smoothstep(0.0, 165.0, pressure_kpa[wheel_index])
	var over := smoothstep(285.0, 345.0, pressure_kpa[wheel_index])
	var bald := smoothstep(0.55, 1.0, wear[wheel_index])
	var bent := suspension_damage[wheel_index]
	return (1.0 - 0.52 * under - 0.15 * over) * (1.0 - 0.27 * bald) * (1.0 - 0.22 * bent)

## Abstract impact-related drivetrain derating; engine heat/flooding are separate.
func power_modifier() -> float:
	return 1.0 - 0.45 * smoothstep(0.25, 1.0, body_damage)

## Service replaces damaged tyres and repairs the running gear. Recovery must not call this.
func repair() -> void:
	body_damage = 0.0
	pressure_kpa.fill(cold_pressure_kpa)
	wear.fill(0.0)
	punctured.fill(false)
	temperature_c.fill(20.0)
	suspension_damage.fill(0.0)
	_air.fill(1.0)

func summary() -> String:
	var worst := 0
	for i in range(1, 4):
		if (punctured[i] and not punctured[worst]) or (punctured[i] == punctured[worst] and pressure_kpa[i] < pressure_kpa[worst]):
			worst = i
	var status := " PUNCTURE" if punctured[worst] else ""
	return "Tyres %s %d kPa%s | tread wear %d%% | damage %d%%" % [
		LABELS[worst], roundi(pressure_kpa[worst]), status,
		roundi(float(wear.max()) * 100.0), roundi(body_damage * 100.0)]
