extends SceneTree
const Motion = preload("res://motion.gd")

func _initialize() -> void:
	var distances := []
	for hz in [60,120,240]:
		var car := Motion.new()
		for i in range(hz * 5):
			car.step(1.0 / hz, 1, 0, 0)
		distances.append(-car.position.z)
		print(hz, " Hz 5s distance m ", -car.position.z, " speed m/s ", car.speed)
		if car.speed < 14 or car.speed > 17 or car.position.x != 0:
			quit(1)
			return
		for i in range(hz * 3):
			car.step(1.0 / hz, 0, 1, 0)
		if car.speed != 0:
			quit(2)
			return
		for i in range(hz):
			car.step(1.0 / hz, -1, 0, 1)
		if car.speed >= 0 or car.yaw >= 0:
			quit(3)
			return
	quit(0 if absf(distances[0] - distances[2]) < 0.05 else 4)
