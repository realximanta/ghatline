extends SceneTree
const A = preload("res://alps.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://stream.gd").new()
	root.add_child(world)
	world.load_at(0,1,true)
	for i in range(1,62):
		var s := fposmod(i*200,A.LENGTH)
		for frame in 300:
			world.load_at(s)
			if world.pending.is_empty():
				break
			await process_frame
		if not world.pending.is_empty() or world.active.size()!=8 or not world.active.has(i%60):
			push_error("stream gap %d" % i)
			quit(1)
			return
	var nav := preload("res://navigator.gd").new()
	nav.hide()
	root.add_child(nav)
	var car := preload("res://motion.gd").new()
	car.position = A.point(380,11)
	nav.update(car,1,true)
	if nav.fuel>=21:
		quit(2)
		return
	car.running = false
	nav.update(car,1,true)
	if not nav.near_pump or nav.fuel<23.9:
		quit(3)
		return
	car.position = A.point(1030,7)
	world.constrain(car,1030)
	if absf(A.offset_at(car.position,1030))>4.31:
		quit(4)
		return
	print("STREAM_PASS 61 transitions, 8 active, pump lockout, fill and guardrail")
	quit()
