extends RefCounted
## Original Alpine terrain art, baked by the existing 200 m cell worker.
## No game RNG, collisions, shaders, textures, lights or per-frame update.
## The distant trees use the existing folded-bough spruce MultiMesh.
const A = preload("res://alps.gd")
const T := TAU / 12000.0
# Separate profiles for a forested valley, a low lake basin and a high cirque.
const SERA_Y := [0., 0., 0., 12., 25., 45., 64., 96., 129.]
const LAGO_Y := [0., 0., 0., 8., 19., 35., 58., 83., 102.]
const VETRO_Y := [0., 0., 0., 19., 42., 61., 80., 119., 153.]

# Smooth mountain summits asymmetrically creased by a transverse, offset ridge
# field. Frequencies are integers on the full loop so cliff crests never jump
# when the stream wraps from station 11999 to zero.
static func _fields(s: float, side: int, k: int, region: String) -> Vector3:
	var phase := 2.27 if region == "lago_bruma" else (4.16 if region == "col_vetro" else 0.32)
	var theta := fposmod(s, A.LENGTH) * T
	var band := float(k - 3)
	var shift := phase + float(side)*1.36 + band*0.16
	var saddle := 0.5 + 0.5*sin(theta*7.0 + shift + 0.67*sin(theta*3.0+phase))
	var rib := 1.0 - absf(sin(theta*19.0 + shift + 0.68*sin(theta*4.0-shift)))
	var spur := 1.0 - absf(sin(theta*41.0 + shift*1.7 - 0.51*cos(theta*11.0)))
	return Vector3(saddle, rib, spur)

static func shape_ground(p: Vector3, s: float, side: int, k: int) -> Vector3:
	var region := A.region_id
	# Pass the roads, tunnel portals, ford and gravel shoulders straight through.
	if k <= 2:
		return p
	# M11 sculpted both the inlet and basin floor. The actual maximum shoreline
	# is 173 m; don't expose little islets through its continuous level surface.
	var transition := 1.0
	if region == "lago_bruma":
		var distance := absf(s-1250.0)
		if side < 0 and k <= 6:
			transition = smoothstep(850.0,1020.0,distance)
		elif k <= 5:
			transition = smoothstep(152.0,200.0,distance)
		if transition == 0.:
			return p
	var base: float = VETRO_Y[k] if region == "col_vetro" else (LAGO_Y[k] if region == "lago_bruma" else SERA_Y[k])
	var f := _fields(s,side,k,region)
	var strength := float(k-2)/6.0
	var scarps := 37.0 if region=="lago_bruma" else (98.0 if region=="col_vetro" else 72.0)
	var prominence := strength*(scarps*f.x*f.x + scarps*0.73*f.y + scarps*0.29*f.z)
	var exposed := base + prominence
	# Shape only the heights of far escarpments and sketched snow gullies, without
	# shifting the road, vegetation anchors or the full-res route coordinates.
	p.y = A.altitude(s) + lerpf(p.y-A.altitude(s), exposed, transition*smoothstep(2.0,4.8,float(k)))
	return p

static func slope_color(s: float, side: int, k: int, height: float, previous: Color) -> Color:
	if k <= 1:
		return previous
	var region := A.region_id
	var f := _fields(s,side,k,region)
	var meadow := Color("9b9f6b") if region=="lago_bruma" else (Color("93917d") if region=="col_vetro" else Color("939267"))
	var green := Color("5e775d") if region=="lago_bruma" else (Color("828676") if region=="col_vetro" else Color("59705b"))
	var stone := Color("a7a6a0") if region=="col_vetro" else Color("969c98")
	var base := meadow.lerp(green,smoothstep(0.0,0.88,0.48*f.x + 0.32*f.y + maxf(height,0.)*0.0019))
	var bedrock := smoothstep(31.0,105.0,height+22.0*f.y-18.0*f.x)
	base = base.lerp(stone.darkened((1.0-f.y)*0.19),bedrock)
	# Snow pools in gullies between the buttresses, with a different climatic
	# snowline on each loop. No uniform white band painted around the skyline.
	var line := 157.0 if region=="col_vetro" else (205.0 if region=="lago_bruma" else 185.0)
	var snow := smoothstep(line-19.0,line+16.0,height + 29.0*(1.0-f.y) - 28.0*f.z)
	return base.lerp(Color("e0e6e5"),snow)

# Integer cell hash, used only to arrange visual tree clusters: no mutable RNG
# or resource allocation shared between asynchronous builders.
static func _pick(n: int) -> float:
	var h := posmod(n*5171 + 71, 65521)
	h = posmod(h*h*83 + h*137 + 19, 65521)
	return float(h)/65521.0

# Exact point on the triangulated ground quad, not a separate continuous
# height approximation that could leave trunks hovering over steep talus.
static func _surface(a: Vector3,b: Vector3,c: Vector3,d: Vector3,u: float,v: float) -> Vector3:
	return a + (b-a)*(u-v) + (c-a)*v if u>=v else a + (c-a)*u + (d-a)*(v-u)

static func append_treeline(cell, s: int, side: int) -> void:
	# One cluster per 20 m per side at most; gaps expose scree couloirs and cut
	# the tree count on the high pass. Render only within the existing stream.
	if s%20 != 0:
		return
	var region := A.region_id
	var key := floori(float(s)/10.0)*7 + (29 if side==1 else 313) + (3137 if region=="lago_bruma" else (4567 if region=="col_vetro" else 0))
	var chance := 0.73 if region=="val_sera" else (0.61 if region=="lago_bruma" else 0.43)
	if _pick(key)>chance:
		return
	# Lake plants belong on the bank/land, not on the broad M11 water sheet.
	if region=="lago_bruma" and absf(s-1250.0)<900.0 and (side<0 or absf(s-1250.0)<160.0):
		return
	var k := 3 + floori(_pick(key+11)*2.99)
	var a: Vector3 = cell.ground(float(s),side,k-1)
	var b: Vector3 = cell.ground(float(s+10),side,k-1)
	var c: Vector3 = cell.ground(float(s+10),side,k)
	var d: Vector3 = cell.ground(float(s),side,k)
	var count := 1 + floori(3.0*_pick(key+41))
	var pivot := _pick(key+97)*0.45
	var green := Color("3e6851") if region=="val_sera" else (Color("68794f") if region=="lago_bruma" else Color("5c6a5d"))
	for j in count:
		var seed_n := key+113*j
		var p := _surface(a,b,c,d,0.08+0.84*_pick(seed_n+31),pivot+0.15*float(j)+0.06*_pick(seed_n+67))
		var size := 7.5 + 7.2*_pick(seed_n+103)
		var width := 0.245
		if region == "col_vetro":
			size *= 0.66 # scattered, windswept krummholz below the cirque
			width = 0.34
		elif region == "lago_bruma":
			width = 0.29 # broader, warmer larch groupings above the shore
		var h := size*(1.0-0.12*float(k-3))
		var yaw := TAU*_pick(seed_n+153)
		var lean := -0.14*float(side) if region=="col_vetro" else 0.045*cos(yaw)
		var basis := Basis(Vector3.UP,yaw)*Basis(Vector3.FORWARD,lean)
		var tint := green.lerp(green.lightened(0.13),_pick(seed_n+213))
		# Keep the crown foot slightly buried; no tiny trunk/shadow geometry
		# needed at these distances. All pylons/trees used by driving are intact.
		cell.pines.append([Transform3D(basis.scaled_local(Vector3(h*width,h,h*width*0.94)),p-Vector3.UP*h*0.07),tint])
