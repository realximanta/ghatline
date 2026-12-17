extends RefCounted

# Provisional rear axle bicycle model, flat asphalt and constant wheel force.
var position := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var rack := 0.0
var mass := 960.0
var wheelbase := 2.4

func step(dt: float, drive: float, brake: float, steering: float) -> void:
	var limit := minf(0.52, atan(7.5 * wheelbase / maxf(speed * speed, 1.0)))
	rack = move_toward(rack, steering * limit, 1.7 * dt)
	var resistance := 0.013 * mass * 9.81 + 0.39 * speed * speed
	var force := drive * minf(3200.0, 40000.0 / maxf(absf(speed), 1.0))
	var before := speed
	speed = move_toward(speed + force * dt / mass, 0.0, (brake * 8.0 + resistance / mass) * dt)
	var travel := (before + speed) * 0.5 * dt
	var turn := travel * tan(rack) / wheelbase
	position += Vector3.FORWARD.rotated(Vector3.UP, yaw + turn * 0.5) * travel
	yaw += turn
