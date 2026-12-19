extends SceneTree
const D = preload("res://dynamics.gd")
var failed := 0

func check(label: String, result: bool, value = "") -> void:
	print("PASS " if result else "FAIL ",label," ",value)
	if not result:
		failed += 1

func launch(gear := 1, hz := 60, seconds := 5) -> RefCounted:
	var car := D.new()
	car.select(gear)
	for tick in hz*seconds:
		car.step(1.0/hz,1,0,0)
	return car

func stop(mu: float) -> float:
	var car = launch()
	car.grip = mu
	var start: float = car.position.z
	var dive := 0.0
	for i in 300:
		car.step(1.0/60,0,1,0)
		dive = minf(dive,car.pitch)
	check("brake hold and nose dive",absf(car.speed)<0.02 and dive < -0.01,car.speed)
	return start-car.position.z

func _initialize() -> void:
	var dt := 1.0/60
	var car = D.new()
	for i in 120:
		car.step(dt,0,0,0)
	check("idle",car.rpm>800 and car.rpm<1000 and absf(car.speed)<0.01,car.rpm)
	car.assist = false
	for i in 120:
		car.step(dt,0,1,0)
	check("stall against brakes",not car.running,car.rpm)
	check("blocked shift",not car.select(2))
	for i in 90:
		car.step(dt,0,1,0,1,true)
	check("restart and select neutral",car.running and car.select(0),car.rpm)
	for i in 240:
		car.step(dt,1,0,0)
	check("neutral rev limit",car.rpm<6650 and car.rpm>6200 and absf(car.speed)<0.01)
	var a = launch()
	check("first gear vs second",a.speed>launch(2).speed and a.speed>9,a.speed)
	check("reverse",launch(-1).speed < -5 and not a.select(-1))
	for hz in [30,120,240]:
		check("tick convergence %d" % hz,a.position.distance_to(launch(1,hz).position)<0.01)
	var dry := stop(0.95)
	var wet := stop(0.52)
	check("dry and wet distances",dry>5 and wet>dry*1.25,[dry,wet])
	var free = launch()
	free.select(0)
	for i in 120:
		a.step(dt,0,0,0)
		free.step(dt,0,0,0)
	check("engine braking",a.speed < free.speed and free.speed<11,[a.speed,free.speed])
	for i in 60:
		free.step(dt,0,0,0.45)
	check("corner, Ackermann, body roll",free.yaw>0.1 and free.steer[0]>free.steer[1] and free.roll>0.005,free.roll)
	car = D.new()
	car.grade = 0.09
	car.select(0)
	for i in 60:
		car.step(dt,0,0,0)
	check("rollback",car.speed < -0.3,car.speed)
	for i in 60:
		car.step(dt,0,1,0)
	check("hill gear selection",car.select(1))
	for i in 240:
		car.step(dt,1,0,0)
	check("hill recovery",car.speed>2,car.speed)
	car = launch()
	car.bumps = true
	car.position.z = -236
	var peak := 0.0
	for i in 180:
		car.step(dt,0.5,0,0)
		peak = maxf(peak,absf(car.heave))
	check("bump and settle",peak>0.005 and absf(car.heave)<0.001,peak)
	var turns := []
	for mode in 3:
		car = D.new()
		car.grip = 0.20 if mode == 2 else 0.95
		var spin := 0.0
		for i in 480:
			car.step(dt,float(i<360),0,float(i>=360),0,false,mode==1 and i>360)
			spin = maxf(spin,absf(car.slip[0]))
		turns.append(car.yaw)
		if mode == 2:
			check("wheelspin on loose surface",spin>1.0,spin)
	check("handbrake rotation and reduced low-grip turn",turns[1]>turns[0]*1.2 and turns[2]<turns[0],turns)
	car = D.new()
	for i in 60*90:
		if car.rpm>4900 and car.gear<5:
			car.select(car.gear+1)
		car.step(dt,1,0,0)
	check("fifth gear sustained speed envelope",car.gear==5 and car.speed>30 and car.speed<50,car.speed)
	quit(1 if failed else 0)
