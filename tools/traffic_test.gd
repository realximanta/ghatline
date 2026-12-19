extends SceneTree
const T = preload("res://traffic.gd")
const A = preload("res://alps.gd")
const V = preload("res://traffic_view.gd")
const J = preload("res://junctions.gd")
const S = preload("res://speed_limits.gd")
var checks := 0
var failures := 0

func check(ok:bool,msg:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL traffic: "+msg)

func zone(_s:float,_dir:int) -> int:
	return 30

func signal_limit(s:float,dir:int,_b:bool,t:float,_others:Array)->float:
	return fposmod((80.0-s)*dir,A.LENGTH) if t<20.0 else INF

# Independent geometry probe approximates a 4.2 m x 1.8 m car envelope.
func _cars_clear(t) -> bool:
	for a in t.cars.size():
		var first: Dictionary=t.cars[a]
		for b in range(a+1,t.cars.size()):
			var second: Dictionary=t.cars[b]
			var ds := absf(wrapf(float(first.s)-float(second.s),-A.LENGTH/2,A.LENGTH/2))
			if ds>6.0:
				continue
			var sa:=float(first.s)
			var sb:=float(second.s)
			var pa:Vector3=t.world_position(first)
			var pb:Vector3=t.world_position(second)
			# Radial x is perpendicular to the station reference direction.
			var rel_x:=absf((pa-pb).dot(A.right((sa+sb)*0.5)))
			var rel_length:=absf((pa-pb).dot(A.right((sa+sb)*0.5).rotated(Vector3.UP,PI*0.5)))
			if rel_x<1.8 and rel_length<4.2:
				return false
	return true

func _initialize() -> void:
	call_deferred("exercise")

func exercise() -> void:
	var t:=T.new()
	t.configure(0)
	t.tick(1/60.0,A.point(0))
	check(t.cars.is_empty(),"zero density")
	check(t.clock>0.0,"signal clock advances with traffic off")
	t.configure(3)
	check(t.cars.size()==20,"pool bounded high")
	check(t.lateral(0,1,false)>0 and t.lateral(0,-1,false)<0,"continental driving side")
	check(t.lateral(3000,1,true)>t.lateral(3000,1,false)+25,"gravel lane geometry")
	check(t.ahead(A.LENGTH-3,3,1,false)<8,"seam metric")
	var original_clock:=t.clock
	t.configure(1)
	check(is_equal_approx(original_clock,t.clock),"density change preserves signal clock")
	t.cars.resize(1)
	t.cars[0].s=100.0
	t.cars[0].dir=1
	t.cars[0].speed=10.0
	t.cars[0].branch=false
	check(t.has_conflict(120.0),"approaching mainline traffic conflicts")
	check(not t.has_conflict(80.0),"departing mainline traffic not a conflict")
	check(not t.has_conflict(120.0,3.0,-1),"yield excludes irrelevant direction")
	t.configure(3)
	var mv:=V.new()
	root.add_child(mv)
	mv.sync(t)
	check(mv.bodies.instance_count==20*6 and mv.wheels.instance_count==20*4,"pooled view")
	t.configure(1)
	t.cars.resize(1)
	t.cars[0].s=45.0
	t.cars[0].dir=1
	t.cars[0].branch=false
	t.cars[0].speed=8.0
	for i in 1195:
		t.tick(1.0/60,A.point(0,14),zone,signal_limit)
	check(float(t.cars[0].s)>68.0 and float(t.cars[0].s)<80.0 and float(t.cars[0].speed)<0.2,"stops at controlled line")
	for i in 600:
		t.tick(1.0/60,A.point(0,14),zone,signal_limit)
	check(float(t.cars[0].s)>90.0 and float(t.cars[0].speed)>2.0,"resumes after green")
	t.cars[0].s=100.0
	t.cars[0].speed=8.0
	for i in 1000:
		t.tick(1.0/60,A.point(140,2.15),zone)
	check(float(t.cars[0].s)<136.0 and float(t.cars[0].speed)<0.15,"stopped player respected")
	t.configure(3)
	for i in 1800:
		t.tick(1.0/60,A.point(0,16),zone)
	var safe:=true
	var obey:=true
	for c in t.cars:
		obey=obey and float(c.speed)<=30.0/3.6+0.02
		for o in t.cars:
			if int(o.id)!=int(c.id) and int(o.dir)==int(c.dir) and absf(wrapf(float(o.s)-float(c.s),-A.LENGTH/2,A.LENGTH/2))<5:
				safe=false
	check(safe,"no same-lane overlap in representative traffic")
	check(obey,"normal traffic settles under the limit")
	t.tick(1.0/60,A.point(6500))
	var near:=true
	for c in t.cars:
		near=near and absf(wrapf(float(c.s)-6500,-A.LENGTH/2,A.LENGTH/2))<690
	check(near,"reset reseeds around player")
	# A through car passes first; the yield must then release rather than
	# turning a safe crossover into a long-term standstill.
	t.configure(3,2300.0)
	t.cars.resize(2)
	var first_crossing: Vector2=t._crossings[0]
	t.cars[0].s=first_crossing.x-12.0
	t.cars[0].dir=1
	t.cars[0].branch=false
	t.cars[0].speed=7.0
	t.cars[1].s=first_crossing.y+12.0
	t.cars[1].dir=-1
	t.cars[1].branch=true
	t.cars[1].speed=7.0
	for frame in 150:
		t.tick(1.0/60,A.point(2260.0,24.0),zone)
	check(float(t.cars[1].s)>=first_crossing.y,"spur waits for through vehicle already entering")
	check(float(t.cars[0].s)>first_crossing.x,"through vehicle has priority")
	for frame in 2100:
		t.tick(1.0/60,A.point(first_crossing.x-75.0,2.15),zone)
	check(float(t.cars[1].s)<first_crossing.x,"spur crosses after through car passes despite distant parked player")

	for seed in [2300.0,2400.0,3700.0,3850.0]:
		t.configure(3,seed)
		check(t.cars.size()==20 and _cars_clear(t),"safe seeding near crossover %.0f" % seed)
		var crossover_safe:=true
		for frame in 2600:
			t.tick(1.0/60,A.point(seed,21.0),S.speed_limit,J.traffic_control_limit)
			if not _cars_clear(t):
				crossover_safe=false
				break
		check(crossover_safe,"no car overlap on crossing approaches from %.0f" % seed)
	t.configure(0)
	mv.sync(t)
	check(mv.bodies.instance_count==0 and mv.wheels.instance_count==0,"off removes all visuals")
	print("M5 traffic: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

