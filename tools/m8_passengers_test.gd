extends SceneTree
# Godot --headless --path game --script ../tools/m8_passengers_test.gd
const Crew = preload("res://m8_passengers.gd")
const Alps = preload("res://alps.gd")
const J = preload("res://junction_layout.gd")
const Cell = preload("res://cell.gd")
var checks := 0
var failed := 0
var events: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("M8 passengers: "+label)

func run() -> void:
	var crew := Crew.new()
	root.add_child(crew)
	var car := Node3D.new()
	root.add_child(car)
	crew.attach_vehicle(car)
	crew.boarded.connect(func(r: String,s: String): events.append("board:"+r+":"+s))
	crew.alighted.connect(func(r: String,s: String): events.append("exit:"+r+":"+s))
	var a := Crew.stop_position(0)
	var b := Crew.stop_position(1)
	var c := Crew.stop_position(2)
	var d := Crew.stop_position(3)
	var parked := Alps.point(138.0,6.6)
	var signposts := ["LiftStop0","LiftStop1","LiftStop2","LiftStop3"]
	for i in Crew.STOPS.size():
		var stop: Dictionary = Crew.STOPS[i]
		var p := Crew.stop_position(i)
		expect(float(stop.x)>5.3 and not J.blocks(float(stop.s),float(stop.x),2.1),"stop %d is off traffic/clear of junction" % i)
		var cell := Cell.new()
		cell.build(floori(float(stop.s)/Alps.CELL))
		var clear := true
		for obstacle in cell.solids:
			var center: Vector3 = obstacle[0]
			var clearance := Vector2(center.x-p.x,center.z-p.z).length() - float(obstacle[1])
			clear = clear and clearance > 1.0
		expect(clear,"waiting point clear of world obstacles %d" % i)
	crew.step(1.0/60.0,a)
	expect(crew.has_node("Pedestrian_mira") and not crew.has_node("Pedestrian_luca"),"only nearby waiting pedestrian is rendered")
	expect(crew.has_node(signposts[0]) and not crew.has_node(signposts[2]),"nearby stop sign exists, distant one culled")
	var old_pos: Vector3 = crew.get_node("Pedestrian_mira").position
	crew.step(0.35,a)
	expect(old_pos.distance_to(crew.get_node("Pedestrian_mira").position)>0.05,"waiter paces on the verge")
	expect(crew.seated_count()==0 and crew.status().is_empty(),"fresh run has an empty passenger seat")
	expect(crew.prompt(true,a,parked,0.0).contains("Mira") and crew.prompt(true,a,parked,0.0).contains("Larch petrol"),"prompt discloses rider and requested destination")
	expect(events.is_empty() and crew.seated_count()==0,"previewing does not accept a trip")
	expect(crew.interact(false,a,parked,0.0).is_empty(),"no boarding from driver's seat")
	expect(crew.interact(true,a,b,0.0).is_empty(),"cannot send a passenger to a distant car")
	expect(crew.interact(true,a+Vector3.UP*5.0,parked,0.0).is_empty(),"cannot interact vertically through the scene")
	expect(crew.interact(true,a,parked,0.21).is_empty() and crew.interact(true,a,parked,-0.21).is_empty(),"motion in either direction blocks boarding")
	expect(crew.interact(true,a,parked,NAN).is_empty() and crew.prompt(true,Vector3(INF,0,0),parked,0).is_empty(),"invalid input cannot cause a trip")
	expect(crew.interact(true,b,b,0.0).is_empty(),"empty pickup at destination is ignored")
	expect(not crew.interact(true,a,parked,0.0).is_empty() and events==["board:mira:larch"],"stopped on-foot interaction emits one pickup")
	expect(crew.seated_count()==1 and crew.status().contains("Mira") and crew.status().contains("Larch petrol"),"active trip exposes the rider and destination")
	expect(car.has_node("SeatedPassenger") and not crew.has_node("Pedestrian_mira"),"rider removed from verge, visually seated")
	var seat: Node3D = car.get_node("SeatedPassenger")
	expect(seat.position.x < 0 and seat.position.y>0,"seated on non-driver side")
	car.position = b
	expect(seat.global_position.is_equal_approx(b+Crew.SEAT),"seated passenger travels with car")
	crew.attach_vehicle(car)
	expect(car.get_child_count()==1,"no seat mesh duplication when reattaching")
	expect(crew.interact(true,a,parked,0.0).is_empty() and crew.interact(true,c,c,0.0).is_empty(),"wrong stop does not clear trip or double-book seat")
	expect(crew.interact(false,b,b,0.0).is_empty() and crew.interact(true,b,b,-1.0).is_empty(),"no drive-by drop-off")
	expect(crew.prompt(true,b,b,0.0).contains("Drop off Mira"),"on-foot destination prompt")
	expect(crew.seated_count()==1 and events.size()==1,"rejected actions produce no events")
	expect(not crew.interact(true,b,b,0.0).is_empty() and events[-1]=="exit:mira:larch_petrol","alights exactly once at requested stop")
	expect(crew.seated_count()==0 and not car.has_node("SeatedPassenger") and crew.status().is_empty(),"dropoff empties state and seat")
	expect(crew.has_node("Pedestrian_mira"),"alighting pedestrian appears at destination")
	crew.step(6.0,b)
	expect(not crew.has_node("Pedestrian_mira"),"alighted pedestrian walks away/despawns")
	expect(crew.interact(true,b,b,0).is_empty() and crew.interact(true,a,parked,0).is_empty() and events.size()==2,"finished trip cannot replay/emit duplicate")
	crew.step(0.1,c)
	expect(crew.has_node("Pedestrian_luca") and not crew.has_node(signposts[0]),"second village spawns and previous sign culls")
	expect(crew.interact(true,c,c,0.0).contains("Pine petrol"),"independent second rider remains available")
	var replacement := Node3D.new()
	root.add_child(replacement)
	crew.attach_vehicle(replacement)
	expect(not car.has_node("SeatedPassenger") and replacement.has_node("SeatedPassenger"),"car reattachment moves seated visual without duplication")
	expect(crew.interact(true,d,d,0.0).contains("Thanks") and events.size()==4,"both offline itineraries complete")
	crew.free()
	replacement.free()
	car.free()
	print("M8 passengers: %d checks / %d failed" % [checks,failed])
	quit(1 if failed else 0)
