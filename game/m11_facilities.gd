extends RefCounted
## Curated navigable facilities. All station values use Alps' reference-circle
## coordinate, not odometer metres; main/branch road distances are measured.
## The shelters and markers are original and are baked into each streamed cell.
const A = preload("res://alps.gd")
const RegionData = preload("res://m11_regions.gd")
const FACILITIES := {
	"lago_bruma":[
		["quay","Bruma Quay",160.0,"village",false],
		["mora_fuel","Mora petrol",760.0,"fuel",false],
		["dam","Dam crossing",1250.0,"bridge",false],
		["orla","Orla centre",4550.0,"village",false],
		["mora_rest","Mora rest",5770.0,"rest",false],
		["riva_fuel","Riva petrol",6900.0,"fuel",false],
		["reeds","Reed lookout",8100.0,"lookout",true],
		["ferry","Ferry crossing",9300.0,"bridge",false]],
	"col_vetro":[
		["basso","Passo Basso",160.0,"village",false],
		["sella_fuel","Sella petrol",500.0,"fuel",false],
		["lantern","Lantern tunnel",1840.0,"tunnel",false],
		["pietra","Pietra village",5030.0,"village",false],
		["baita","Baita rest",5630.0,"rest",false],
		["alta_fuel","Alta petrol",6880.0,"fuel",false],
		["glass","Glass lookout",8540.0,"lookout",true],
		["north","North saddle",9900.0,"village",false]]
}

static func catalog(region_id: String) -> Array:
	# Call only on region change, never allocate this on the physics hot path.
	if FACILITIES.has(region_id):
		return FACILITIES[region_id]
	if region_id != "val_sera":
		return []
	var result := []
	for i in A.POI.size():
		var s := float(A.POI[i])
		result.append(["val_%d"%i,A.NAMES[i],s,"fuel" if s==380.0 or s==7600.0 else "place",s==3100.0])
	return result

static func pumps_for(id: String) -> Array:
	return RegionData.pumps(id) if id in RegionData.IDS else []

static func pump_index(id: String, s: float, x: float, pedestrian := false) -> int:
	if not is_finite(s) or not is_finite(x):
		return -1
	if (pedestrian and (x<8.0 or x>24.0)) or (not pedestrian and (x<=8.0 or x>=24.0)):
		return -1
	var stations := pumps_for(id)
	for i in stations.size():
		if absf(wrapf(s-float(stations[i]),-6000.0,6000.0)) < (15.0 if pedestrian else 14.0):
			return i
	return -1

static func spur_x(row: Array) -> float:
	return A.spur(float(row[2])) if bool(row[4]) else 0.0

static func reserved(region_id:String,s:float,x:float,clearance:=0.0) -> bool:
	if not FACILITIES.has(region_id):
		return false
	for row in FACILITIES[region_id]:
		var ss:=float(row[2]); var kind:=String(row[3])
		if kind not in ["fuel","lookout","rest"]:
			continue
		if absf(s-ss)>(43.0 if kind=="fuel" else 28.0)+clearance:
			continue
		var lane:=A.spur(s) if bool(row[4]) else 0.0
		if x>=lane+3.0-clearance and x<=lane+(29.0 if kind=="fuel" else 22.0)+clearance:
			return true
	return false

static func append_cell(cell,region_id:String,id:int) -> void:
	if not FACILITIES.has(region_id):
		return
	for row in FACILITIES[region_id]:
		var s:=float(row[2]); var kind:=String(row[3])
		if int(floor(s/float(A.CELL)))!=id or kind not in ["fuel","rest","lookout"]:
			continue
		if kind=="fuel":
			cell.station(s)
			continue
		# A pocket on the outer shoulder: entry, camera position and pedestrian
		# exit are deliberately left clear of collision proxies. No separate nodes.
		var branch := bool(row[4]); var off:=spur_x(row)
		var timber:=Color("735746"); var enamel:=Color("3a716f") if region_id=="lago_bruma" else Color("995745")
		for k in range(-18,18,3):
			var half_width:=9.5 * clampf(minf(float(k+21),float(18-k))/8.0,.12,1.0)
			var edge:=3.35 if branch else 4.45
			cell.ribbon(s+k,s+k+3,edge,edge+half_width,0.008,Color("8f8875"),branch,2.0)
		cell.box(s+2.0,off+15.2,0.16,Vector3(4,.26,5.8),Color("8f918c"))
		cell.box(s+2.0,off+16.6,0.82,Vector3(.38,.97,4.5),timber)
		cell.box(s+2.0,off+15.92,.53,Vector3(1.05,.22,4.4),timber)
		if kind=="rest":
			for dz in [-2.25,2.25]:
				cell.box(s+2+dz,off+16.8,1.45,Vector3(.22,2.8,.22),timber)
			cell.box(s+2,off+15.8,2.82,Vector3(3.7,.22,5.8),enamel,-.12)
		else:
			cell.box(s+4.1,off+14.2,1.2,Vector3(.24,2.4,.24),timber)
			cell.box(s+4.1,off+14.2,2.22,Vector3(1.68,.64,.14),enamel)
		# Leave entrance and inner shoulder accessible. These two proxies
		# protect the bench/shelter, not the scenic pad beside them.
		for delta in [-.55,2.65]:
			cell.solids.append([A.point(s+delta,off+16.4),1.2])
