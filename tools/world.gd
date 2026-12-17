extends SceneTree
const A = preload("res://alps.gd")
var failures := 0

func expect(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1
	else:
		print("PASS ",label)

func _initialize() -> void:
	var worst := 0.0
	var grade := 0.0
	for s in 12000:
		for offset in [0.0,A.spur(s)]:
			var p := A.point(s,offset)
			var u := A.station(p)
			worst = maxf(worst,absf(wrapf(u-s,-6000,6000)),)
			grade = maxf(grade,absf(A.slope(p,A.heading(s))))
	print("length m ",A.route_length(0,12000)," branch m ",A.route_length(2250,3950,true)," peak grade rad ",grade," station error m ",worst)
	expect(worst<0.01,"road query invertibility")
	expect(grade>0.03 and grade<0.12,"bounded mountain grades")
	expect(A.point(0).distance_to(A.point(12000))<0.002,"loop seam")
	expect(A.spur(2250)==0 and A.spur(3950)==0 and A.spur(3100)>80,"fork and rejoin")
	var car := preload("res://motion.gd").new()
	for test in [[600,0,"Wet"],[3100,A.spur(3100),"Gravel"],[3100,40,"Grass"],[380,16,"Dry"]]:
		car.position = A.point(test[0],test[1])
		A.sample(car)
		expect(car.surface==test[2],test[2])
	quit(failures)
