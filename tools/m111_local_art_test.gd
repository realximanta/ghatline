extends SceneTree
## Proof that the landmark artist touches only batched vertex data and water
## shares a continuous, opaque cross-cell surface. No GPU timings inferred.
const A=preload("res://alps.gd")
const Cell=preload("res://cell.gd")
const Scenery=preload("res://m11_scenery.gd")
const Art=preload("res://m111_local_art.gd")
var count:=0
var failures:=0

func verify(ok:bool,note:String)->void:
	count+=1
	if not ok:
		failures+=1
		push_error("M11.1 local environment: "+note)

func art_at(s:int):
	var c:=Cell.new()
	c.rng.seed=711
	Art.append_at(c,s,Scenery.lake_level())
	return c

func all_valid(c)->bool:
	if c.verts.size()!=c.colors.size() or c.verts.size()!=c.normals.size() or c.verts.size()!=c.material_kinds.size(): return false
	for i in range(0,c.verts.size(),3):
		if not c.verts[i].is_finite() or c.normals[i].length_squared()<0.95: return false
		if c.material_kinds[i]!=c.material_kinds[i+1] or c.material_kinds[i]!=c.material_kinds[i+2]: return false
		for j in 3:
			if c.colors[i+j].a!=1.0: return false
	return true

func water_edge(c,s:int)->Dictionary:
	var unique:={}
	for i in c.verts.size():
		var v:Vector3=c.verts[i]
		if absf(float(A.station(v))-s)<0.03:
			unique[roundi(A.offset_at(v,s)*100)]=c.colors[i]
	return unique

func _initialize()->void:
	for rid:String in ["lago_bruma","col_vetro"]:
		A.set_region(rid)
		var village_stations:Array=[160,4550] if rid=="lago_bruma" else [160,5030,9900]
		for s:int in village_stations:
			var c=art_at(s)
			var c2=art_at(s)
			verify(c.verts.size()>140 and c.verts.size()<820 and all_valid(c),rid+" complete opaque mesh within budget at "+str(s))
			verify(c.verts==c2.verts and c.colors==c2.colors and c.rng.state==c2.rng.state,rid+" deterministic bake at "+str(s))
			var virgin:=Cell.new(); virgin.rng.seed=711
			verify(c.solids.is_empty() and c.boxes.is_empty() and c.pines.is_empty() and c.rng.state==virgin.rng.state,rid+" no props/proxies or RNG consumption")
			var safe:=true
			for v:Vector3 in c.verts:
				var station:=A.station(v)
				if A.offset_at(v,station)>-29.3: safe=false
			verify(safe,rid+" every landmark vertex outside drivable/walkable strip")
		for s:int in A.pump_stations():
			var fascia=art_at(s)
			var high:bool=not fascia.verts.is_empty()
			for p:Vector3 in fascia.verts:
				if p.y-A.altitude(s)<5.0: high=false
			verify(high and all_valid(fascia) and fascia.solids.is_empty(),rid+" canopy art overhead; no collision or lane changes")
		var stop:=8100 if rid=="lago_bruma" else 8540
		var plaque=art_at(stop)
		verify(plaque.verts.size()==30 and all_valid(plaque) and plaque.solids.is_empty(),rid+" existing turnout sign receives artwork only")
		var river:=Cell.new()
		Scenery.append_river(river,9300,9305)
		var physical:=true
		for i in river.verts.size():
			var p:Vector3=river.verts[i]
			var st:=A.station(p)
			if absf(p.y-(A.altitude(st)-9.0))>0.005 or river.material_kinds[i].x!=9.0: physical=false
		verify(physical and river.verts.size()==12 and all_valid(river),rid+" sloped stream retains endpoints, height and opaque kind")
	A.set_region("lago_bruma")
	var previous:=Cell.new(); var dry:=Cell.new(); var following:=Cell.new()
	Scenery.append_lake(previous,1195,1200); Scenery.append_lake(following,1200,1205); Scenery.append_lake(dry,100,105)
	verify(dry.verts.is_empty(),"reservoir does not extend into dry land")
	verify(water_edge(previous,1200)==water_edge(following,1200) and water_edge(previous,1200).size()==3,"lake position AND colour match across cell seam")
	var mouth:=Cell.new(); Scenery.append_inlet(mouth,1200,1205)
	var shore:=water_edge(following,1200); var inlet:=water_edge(mouth,1200); var shared:=0
	for key in inlet:
		if shore.has(key) and inlet[key]==shore[key]: shared+=1
	verify(shared==1,"viaduct inlet meets the reservoir at the same level and pigment")
	for s:int in [400,630,1200,2095]:
		var c:=Cell.new(); Scenery.append_lake(c,s,s+5)
		var normal:=not c.verts.is_empty() and all_valid(c)
		for i in c.verts.size():
			if absf(c.verts[i].y-Scenery.lake_level())>0.001 or c.material_kinds[i].x!=9.0: normal=false
		verify(normal,"level opaque water and non-degenerate tips at "+str(s))
	var boat=art_at(1230)
	var secure:bool=boat.verts.size()>70 and all_valid(boat)
	for p:Vector3 in boat.verts:
		if absf(A.offset_at(p,A.station(p)))<5.0 or p.y-Scenery.lake_level()>1.2: secure=false
	verify(secure and boat.solids.is_empty(),"skiff tied beyond bridge corridor with gunwale on the actual water")
	A.set_region("val_sera")
	verify(art_at(160).verts.is_empty() and art_at(1230).verts.is_empty(),"original Val Sera not repopulated")
	print("M11.1 local art: %d/%d checks"%[count-failures,count])
	if failures==0: print("GHATLINE_M111_LOCAL_ART_PASS")
	quit(int(failures>0))
