extends SceneTree
const A = preload("res://alps.gd")
const Car = preload("res://motion.gd")
func _initialize() -> void:
	var car := Car.new()
	var last := 0.0
	var progress := 0.0
	var error := 0.0
	var peak := 0.0
	for i in 95000:
		var s := A.station(car.position)
		progress += wrapf(s-last,-6000,6000)
		if progress>=11999.99 and last>11995 and s<1:
			print("LAP_PASS seconds ",i/60.0," max offset ",error," peak speed ",peak)
			quit()
			return
		var offset := absf(A.offset_at(car.position,s))
		error = maxf(error,offset)
		peak = maxf(peak,car.speed)
		if offset>4.1 or not car.running:
			print("LAP_FAIL at ",s," speed ",car.speed," offset ",offset)
			quit(1)
			return
		var target := A.point(s+11)-car.position
		var angle := wrapf(atan2(-target.x,-target.z)-car.yaw,-PI,PI)
		var lock := minf(0.54,atan(28.0/maxf(car.speed*car.speed,1.0)))
		if car.speed>9 and car.gear==1:
			car.select(2)
		A.sample(car)
		car.step(1.0/60,clampf((14-car.speed)*0.5,0,1),clampf((car.speed-15)*0.2,0,1),clampf(0.45*angle/lock,-1,1))
		last = s
	print("lap timeout ",last)
	quit(2)
