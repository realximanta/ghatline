extends RefCounted
## Original, unlicensed-brand vehicle equivalents. All parameters are fictional
## engineering estimates for gameplay, not measurements of production vehicles.
## SI units except rpm, kPa, Ah, litres, and dimensionless gear/drive ratios.
const K := preload("res://kaveri.gd")
const DEFAULT := "kaveri"
const IDS := ["kaveri", "nilgiri", "satpura", "konkan"]

# R, N, 1..5 for every gearbox. FRONT measures axle-to-CG distance, not
# weight fraction. Damping is bump/rebound (N*s/m); brakes are per wheel Nm.
static func profile(id: String) -> Dictionary:
	if not IDS.has(id):
		return {}
	var p := {
		"id": id, "display_name": "Kaveri", "category": "Light hatchback", "drive": "FWD",
		"length": 3.80, "width": 1.65, "body_height": 1.54, "mass": K.MASS,
		"wheelbase": K.WHEELBASE, "track": K.TRACK, "front": K.FRONT, "cg_height": K.HEIGHT,
		"radius": K.RADIUS, "wheel_inertia": K.WHEEL_INERTIA, "engine_inertia": K.ENGINE_INERTIA,
		"final": K.FINAL, "ratios": K.RATIOS, "rpm": K.RPM, "nm": K.NM, "redline": 6450.0,
		"clutch_nm": 155.0, "drag": 0.40, "steer_rad": 0.54, "highspeed_steer": 28.0,
		"steer_rate": 1.0, "spring": 24500.0, "bump": 1850.0, "rebound": 2450.0,
		"antiroll": 4200.0, "load_cap": 12500.0, "brake_front": 1020.0, "brake_rear": 485.0,
		"handbrake": 1150.0, "corner_stiff": 37000.0, "pitch_i": 1350.0, "roll_i": 440.0,
		"yaw_i": 1250.0, "fuel_l": 35.0, "battery_ah": 32.0, "tyre_kpa": 220.0,
		"intake_m": 0.49, "damage_factor": 1.0
	}
	match id:
		"nilgiri":
			p.merge({
				"display_name": "Nilgiri", "category": "Compact crossover", "mass": 1280.0,
				"length": 3.99, "width": 1.78, "body_height": 1.66, "wheelbase": 2.51,
				"track": 1.54, "front": 1.08, "cg_height": 0.59, "radius": 0.335,
				"engine_inertia": 0.235, "wheel_inertia": 1.42, "final": 4.23,
				"ratios": [-3.36,0.0,3.61,2.03,1.38,1.03,0.82],
				"rpm": [0,900,1800,2900,4500,5700,6350], "nm": [64,83,128,155,149,123,81],
				"redline": 6100.0, "clutch_nm": 230.0, "drag": 0.49,
				"steer_rad": 0.50, "highspeed_steer": 25.0, "steer_rate": 0.90,
				"spring": 29300.0, "bump": 2230.0, "rebound": 3000.0, "antiroll": 5700.0,
				"load_cap": 15800.0, "brake_front": 1290.0, "brake_rear": 650.0,
				"handbrake": 1400.0, "corner_stiff": 44100.0, "pitch_i": 1950.0,
				"roll_i": 630.0, "yaw_i": 1880.0, "fuel_l": 44.0, "battery_ah": 48.0,
				"tyre_kpa": 230.0, "intake_m": 0.55, "damage_factor": 0.93
			}, true)
		"satpura":
			p.merge({
				"display_name": "Satpura", "category": "Off-road SUV", "drive": "2H/4H", "mass": 1780.0,
				"length": 4.16, "width": 1.86, "body_height": 1.87, "wheelbase": 2.60,
				"track": 1.58, "front": 1.24, "cg_height": 0.73, "radius": 0.375,
				"engine_inertia": 0.36, "wheel_inertia": 2.10, "final": 4.65,
				"ratios": [-3.85,0.0,4.28,2.42,1.53,1.07,0.84],
				"rpm": [0,900,1500,2200,3000,4000,4700], "nm": [92,134,209,238,225,171,104],
				"redline": 4400.0, "clutch_nm": 330.0, "drag": 0.66,
				"steer_rad": 0.46, "highspeed_steer": 22.0, "steer_rate": 0.72,
				"spring": 30300.0, "bump": 2590.0, "rebound": 3480.0, "antiroll": 4900.0,
				"load_cap": 20800.0, "brake_front": 1580.0, "brake_rear": 875.0,
				"handbrake": 1880.0, "corner_stiff": 41600.0, "pitch_i": 2940.0,
				"roll_i": 1050.0, "yaw_i": 2810.0, "fuel_l": 59.0, "battery_ah": 65.0,
				"tyre_kpa": 240.0, "intake_m": 0.70, "damage_factor": 0.80
			}, true)
		"konkan":
			p.merge({
				"display_name": "Konkan", "category": "Touring hatchback", "mass": 1065.0,
				"length": 3.82, "width": 1.70, "body_height": 1.50, "wheelbase": 2.47,
				"track": 1.50, "front": 1.04, "cg_height": 0.465, "radius": 0.305,
				"engine_inertia": 0.17, "wheel_inertia": 1.12, "final": 4.26,
				"ratios": [-3.19,0.0,3.40,2.16,1.48,1.12,0.89],
				"rpm": [0,900,2000,3500,5100,6300,7100], "nm": [62,74,93,125,142,125,87],
				"redline": 6800.0, "clutch_nm": 200.0, "drag": 0.405,
				"steer_rad": 0.55, "highspeed_steer": 31.0, "steer_rate": 1.18,
				"spring": 31600.0, "bump": 2080.0, "rebound": 2750.0, "antiroll": 6500.0,
				"load_cap": 13600.0, "brake_front": 1160.0, "brake_rear": 535.0,
				"handbrake": 1280.0, "corner_stiff": 43300.0, "pitch_i": 1450.0,
				"roll_i": 475.0, "yaw_i": 1320.0, "fuel_l": 39.0, "battery_ah": 36.0,
				"tyre_kpa": 225.0, "intake_m": 0.46, "damage_factor": 1.03
			}, true)
	return p.duplicate(true)
