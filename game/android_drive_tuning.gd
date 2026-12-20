extends RefCounted

## Tune the driver's input, not the car; Windows uses none of this.
static func steering_target(input: float, speed_mps: float, sensitivity: float) -> float:
	var x := clampf(input, -1.0, 1.0)
	var magnitude := absf(x)
	if magnitude <= 0.025:
		return 0.0
	magnitude = (magnitude - 0.025) / 0.975
	var progressive := lerpf(magnitude, magnitude * magnitude, 0.60)
	# Parking keeps full lock; quicker corners need less rack travel.
	var cap := lerpf(1.0, 0.58, smoothstep(4.0, 29.0, absf(speed_mps)))
	return signf(x) * minf(progressive * sensitivity, 1.0) * cap

static func ramp(current: float, target: float, dt: float, response: float, max_rate: float) -> float:
	var step := (target - current) * (1.0 - exp(-response * dt))
	return current + clampf(step, -max_rate * dt, max_rate * dt)
