extends RefCounted
## Fixed-step, bounded traffic for Val Sera. NPC positions use the M4 road station,
## but speeds, bumper gaps and braking are in metres/metres per second.
const A = preload("res://alps.gd")
const COUNTS := [0, 6, 12, 20]
const LANE_OFFSET := 2.15
const GAP := 2.8
const CAR_LEN := 4.2
const METRIC_STEP := 10
const FAR := 690.0
const INFINITY_DISTANCE := 1000000.0

var cars: Array[Dictionary] = []
var density := 2
var traffic_side := 1 # +1 continental right-hand; -1 future left-hand map.
var clock := 0.0
var _metric_main := PackedFloat32Array()
var _metric_branch := PackedFloat32Array()
var _totals := PackedFloat32Array()
var _player_last := -1.0
var _player_abs_speed := 0.0

func _init() -> void:
	for branch: bool in [false, true]:
		var table := PackedFloat32Array([0.0])
		var prev := A.point(0)
		for i in range(1, int(A.LENGTH / METRIC_STEP) + 1):
			var s := float(i * METRIC_STEP)
			var next := A.point(s, A.spur(s) if branch else 0.0)
			table.append(table[-1] + prev.distance_to(next))
			prev = next
		_totals.append(table[-1])
		if branch:
			_metric_branch = table
		else:
			_metric_main = table

func arc(s: float, branch: bool) -> float:
	var u := fposmod(s, A.LENGTH) / METRIC_STEP
	var lut := _metric_branch if branch else _metric_main
	var idx := mini(floori(u), lut.size() - 2)
	return lerpf(lut[idx], lut[idx + 1], u - idx)

func _metres_per_station(s: float, branch: bool) -> float:
	var lut := _metric_branch if branch else _metric_main
	var i := mini(floori(fposmod(s,A.LENGTH) / METRIC_STEP), lut.size() - 2)
	return (lut[i+1] - lut[i]) / METRIC_STEP

func ahead(s: float, other_s: float, direction: int, branch: bool) -> float:
	return fposmod((arc(other_s, branch) - arc(s, branch)) * direction, _totals[int(branch)])

func lateral(s: float, direction: int, branch: bool) -> float:
	return (A.spur(s) if branch else 0.0) + direction * traffic_side * LANE_OFFSET

func _near_station(a: float, b: float) -> float:
	return absf(wrapf(a-b, -0.5*A.LENGTH, 0.5*A.LENGTH))

func configure(level: int, player_s := 0.0, side := 1) -> void:
	density = clampi(level,0,COUNTS.size()-1)
	traffic_side = -1 if side < 0 else 1
	cars.clear()
	_player_last = player_s
	_player_abs_speed = 0.0
	for i in int(COUNTS[density]):
		# Groups seed behind and ahead, without ever spawning on the player.
		var direction := 1 if i % 2 == 0 else -1
		var row := floori(i / 2.0)
		var offset := (52.0 + row * 49.0 + (16.0 if direction == -1 else 0.0)) * (1 if row % 2 == 0 else -1)
		cars.append({"id":i, "s":fposmod(player_s+offset,A.LENGTH), "dir":direction,
			"branch":i%3==1, "speed":6.0+i%4, "bias":0.79+0.037*(i%6),
			"braking":false, "target":0.0, "clearance":INFINITY_DISTANCE, "meters":0.0})

func _candidate_clear(s:float, lane:int, slot:int) -> bool:
	for i in cars.size():
		if i != slot and int(cars[i].dir) == lane and _near_station(float(cars[i].s),s)<40:
			return false
	return true

func _recycle(player_s:float) -> void:
	for i in cars.size():
		var c:Dictionary=cars[i]
		if _near_station(float(c.s),player_s) < FAR:
			continue
		# Feed from well outside the near field. Never teleport a visible close car
		# during regular driving. A bounded search avoids overlap when traffic jams.
		var dir:= int(c.dir)
		for j in 12:
			var offset:=560.0 + fposmod(i*31+j*23,94.0)
			var ns:=fposmod(player_s-dir*offset,A.LENGTH)
			if _candidate_clear(ns,dir,i):
				c.s=ns
				c.speed=7.0
				break

## Limit callback: (s, direction) -> km/h.
## Control callback: (s, direction, on_spur, clock, mainline_stations) -> forward station units to a required
## stop, or INF when permitted. Can be left empty for uncontrolled-road tests.
func tick(dt:float, player_pos:Vector3, limit:Callable=Callable(), control:Callable=Callable()) -> void:
	if dt<=0.0:
		return
	dt=minf(dt,0.1)
	clock+=dt
	if cars.is_empty():
		return
	var ps:=A.station(player_pos)
	var px:=A.offset_at(player_pos,ps)
	if _player_last >= 0 and _near_station(ps,_player_last) > FAR:
		# Explicit recovery/teleport, not a normal simulation frame.
		configure(density,ps,traffic_side)
	var player_v:=wrapf(arc(ps,false)-arc(_player_last,false),-_totals[0]*0.5,_totals[0]*0.5)/dt if _player_last>=0 else 0.0
	_player_abs_speed=clampf(player_v,-80,80)
	_player_last=ps
	_recycle(ps)
	# Compute all commands from the same pre-step positions and velocities.
	for i in cars.size():
		var c:Dictionary=cars[i]
		var s:=float(c.s)
		var d:=int(c.dir)
		var b:=bool(c.branch)
		var v:=float(c.speed)
		var kph := float(limit.call(s,d)) if limit.is_valid() else (30.0 if A.village(s) else 60.0)
		var legal:=maxf(kph,0.0)/3.6
		var desired:=legal*float(c.bias)
		# Brake ahead of posted zone changes, rather than at the sign itself.
		if limit.is_valid():
			for delta_s in [12.0,28.0,48.0]:
				var upcoming:=fposmod(s+d*float(delta_s),A.LENGTH)
				var upcoming_v:=maxf(0.0,float(limit.call(upcoming,d)))*float(c.bias)/3.6
				var runway:=maxf(0.0,ahead(s,upcoming,d,b)-7.0)
				desired=minf(desired,sqrt(upcoming_v*upcoming_v+2.0*3.2*runway))
		if b and A.spur(s)>3.0:
			desired=minf(desired,7.5)
		if A.wet(s):
			desired*=0.88
		var clearance:=INFINITY_DISTANCE
		var lead_speed:=0.0
		for j in cars.size():
			if i==j:
				continue
			var leader:Dictionary=cars[j]
			var ts:=float(leader.s)
			if int(leader.dir)!=d or _near_station(s,ts)>125:
				continue
			if b!=bool(leader.branch) and A.spur(ts)>2.4:
				continue
			var dist:=ahead(s,ts,d,b)-CAR_LEN
			if dist<clearance:
				clearance=dist
				lead_speed=float(leader.speed)
		if _near_station(s,ps)<125 and absf(px-lateral(ps,d,b))<2.15:
			var pd:=ahead(s,ps,d,b)-CAR_LEN
			if pd<clearance:
				clearance=pd
				lead_speed=maxf(0.0,d*_player_abs_speed)
		if control.is_valid():
			var occupied:Array=[]
			if b and A.spur(s)>0.0:
				for j in cars.size():
					if j!=i and (not bool(cars[j].branch) or A.spur(float(cars[j].s))==0.0):
						occupied.append(float(cars[j].s))
				if absf(px)<4.2:
					occupied.append(ps)
			var line:=float(control.call(s,d,b and A.spur(s)>0.0,clock,occupied))*_metres_per_station(s,b)
			if line<clearance:
				clearance=line
				lead_speed=0.0
		var max_gap:=maxf(0.0,clearance-GAP)
		if clearance<INFINITY_DISTANCE:
			var safe:=sqrt(lead_speed*lead_speed+2.0*3.8*max_gap)
			desired=minf(desired,minf(safe,lead_speed+max_gap/1.6))
		c.target=maxf(desired,0.0)
		c.clearance=max_gap
		c.braking=(desired<v-0.3)
	for c in cars:
		var old_v:=float(c.speed)
		var v:=move_toward(old_v,float(c.target),dt*(4.8 if old_v>float(c.target) else 1.5))
		var distance:=minf(0.5*(v+old_v)*dt,float(c.clearance))
		if distance+0.00001<0.5*(v+old_v)*dt:
			v=0.0
		c.speed=v
		c.meters=float(c.meters)+distance
		c.s=fposmod(float(c.s)+int(c.dir)*distance/_metres_per_station(float(c.s),bool(c.branch)),A.LENGTH)

func world_position(c:Dictionary) -> Vector3:
	var s:=float(c.s)
	return A.point(s,lateral(s,int(c.dir),bool(c.branch)))

func world_transform(c:Dictionary) -> Transform3D:
	var d:=int(c.dir)
	var s:=float(c.s)
	var p:=world_position(c)
	var ps:=fposmod(s+d,A.LENGTH)
	var forward:=A.point(ps,lateral(ps,d,bool(c.branch)))-p
	return Transform3D(Basis.looking_at(forward.normalized(),Vector3.UP),p)

## Is a mainline car occupying or about to enter this conflict from either side?
## Actual velocity distinguishes an approaching vehicle from a departing one.
func has_conflict(conflict_station:float,horizon:=3.0) -> bool:
	for c in cars:
		var s:=float(c.s)
		if _near_station(s,conflict_station)>100.0 or (bool(c.branch) and A.spur(s)>2.5):
			continue
		var d:=int(c.dir)
		var forward:=ahead(s,conflict_station,d,false)
		var behind:=ahead(conflict_station,s,d,false)
		if minf(forward,behind)<CAR_LEN*0.5+1.0:
			return true
		if forward<=maxf(0.0,float(c.speed))*horizon+CAR_LEN*0.5:
			return true
	return false

