extends RefCounted
## M7 serviceable systems for the fictional Kaveri. The crankshaft, ignition and
## fuel remain owned by the existing dynamics, equipment and navigation systems.
## Battery values use a 12 V, 32 Ah reference pack; currents in A, time in s.
## Electrical and maintenance time are compressed for playable trip lengths.

const CAPACITY_AH := 32.0
const ELECTRICAL_TIME_SCALE := 12.0
const START_LOAD_A := 150.0
const START_PULSE_S := 0.85
const START_RESERVE := 0.12
const HEADLIGHT_LOAD_A := 10.0
const RUN_LOAD_A := 8.0
const OVERHEAT_C := 108.0
const REDLINE_RPM := 6450.0

var battery_capacity_ah := CAPACITY_AH
var redline_rpm := REDLINE_RPM
var battery_soc := 0.9
var coolant_c := 20.0
var wear := 0.0
var oil_condition := 1.0
var alternator_amps := 0.0
var net_battery_amps := 0.0
var alternator_charging := false

func can_start() -> bool:
	return battery_soc >= START_RESERVE

func consume_start() -> bool:
	if not can_start():
		return false
	battery_soc = maxf(0.0, battery_soc - START_LOAD_A * START_PULSE_S * ELECTRICAL_TIME_SCALE / (battery_capacity_ah * 3600.0))
	return true

## No Nodes, timers or random rolls. Time advances only when called by the
## driving simulation. Returns early on a paused/invalid step without side effects.
func step(dt: float, running: bool, rpm: float, throttle_01: float, speed_mps: float, ambient_c: float, headlights_on := false, accessory_amps := 0.0) -> void:
	if not is_finite(dt) or dt <= 0.0 or not is_finite(rpm) or not is_finite(throttle_01) or not is_finite(speed_mps) or not is_finite(ambient_c) or not is_finite(accessory_amps):
		return
	var ambient := clampf(ambient_c, -55.0, 60.0)
	var revs := clampf(rpm, 0.0, 8500.0)
	var load_01 := clampf(throttle_01, 0.0, 1.0)
	var airflow := clampf(absf(speed_mps) / 22.0, 0.0, 1.0)
	var load_a := (HEADLIGHT_LOAD_A if headlights_on else 0.0) + clampf(accessory_amps, 0.0, 45.0)
	if running:
		load_a += RUN_LOAD_A
	# Belt speed determines available current; regulator supplies only the load
	# plus a charge current which tapers as the pack fills.
	var capacity_a := (56.0 * clampf((revs - 350.0) / 1550.0, 0.0, 1.0)) if running else 0.0
	var charge_a := minf(24.0, maxf(0.0, 1.0 - battery_soc) * 32.0)
	alternator_amps = minf(capacity_a, load_a + charge_a)
	net_battery_amps = alternator_amps - load_a
	battery_soc = clampf(battery_soc + net_battery_amps * dt * ELECTRICAL_TIME_SCALE / (battery_capacity_ah * 3600.0), 0.0, 1.0)
	alternator_charging = net_battery_amps > 0.001 and battery_soc < 1.0

	# A thermostat/fan equilibrium during normal operation; sustained large
	# throttle and RPM produce more waste heat than the radiator can dissipate
	# when near-stationary. Use analytic relaxation to avoid temperature overshoot.
	var target_c := ambient
	var tau_s := 150.0 / (1.0 + airflow)
	if running:
		var stress := load_01 * clampf(revs / redline_rpm, 0.0, 1.2)
		target_c = 85.0 + 0.18 * (ambient - 15.0) + 48.0 * stress - 19.0 * airflow * stress
		tau_s = 65.0
	var old_c := coolant_c
	coolant_c = target_c + (coolant_c - target_c) * exp(-dt / tau_s)
	if not running:
		return
	var mean_c := 0.5 * (coolant_c + old_c)
	var overheat := maxf(0.0, (mean_c - OVERHEAT_C) / 18.0)
	var redline := clampf((revs - (redline_rpm-1250.0)) / 1300.0, 0.0, 1.5) * load_01
	# Zero wear when parked; ordinary use degrades very slowly. Hot, sustained
	# high RPM or spent oil accelerate deterioration, without random failures.
	var oil_loss_per_s := (1.0 + redline * 3.0 + overheat * 8.0) / 36000.0
	oil_condition = clampf(oil_condition - dt * oil_loss_per_s, 0.0, 1.0)
	var oil_stress := clampf((0.25 - oil_condition) / 0.25, 0.0, 1.0)
	wear = clampf(wear + dt * (1.0 + redline * 4.0 + overheat * 20.0 + oil_stress * 5.0) / 90000.0, 0.0, 1.0)

func torque_factor() -> float:
	var heat_loss := smoothstep(OVERHEAT_C, 136.0, coolant_c) * 0.37
	var wear_loss := smoothstep(0.25, 1.0, wear) * 0.35
	return (1.0 - heat_loss) * (1.0 - wear_loss)

## A stationary workshop service (eligibility is checked by the caller).
## It does not instantly cool the block, refill fuel or start the engine.
func service() -> void:
	battery_soc = 1.0
	wear = 0.0
	oil_condition = 1.0
	alternator_amps = 0.0
	net_battery_amps = 0.0
	alternator_charging = false
