extends RefCounted
## Three distinct, finite road sectors. Station is a common angular coordinate,
## NOT physical distance. Use Alps.route_length() for km and navigation.
## Pure, immutable authored route data: no resources, random state, or nodes.
const IDS := ["val_sera","lago_bruma","col_vetro"]
const TITLES := ["Val Sera","Lago Bruma","Col Vetro"]
const VAL_PUMPS := [380,7600]
const LAKE_PUMPS := [760,6900]
const COL_PUMPS := [500,6880]
const VAL_GRAVEL := [Vector2(2250,3950)]
const LAKE_GRAVEL := [Vector2(2250,3950),Vector2(7350,8730)]
const COL_GRAVEL := [Vector2(2250,3950),Vector2(8150,9140)]
const VAL_TUNNELS := [Vector2(1540,1800),Vector2(8440,8760)]
const LAKE_TUNNELS := [Vector2(5350,5570)]
const COL_TUNNELS := [Vector2(1740,1980),Vector2(7700,8040)]
const LAKE_BRIDGES := [Vector2(1150,1350),Vector2(9220,9360)]
const COL_BRIDGES := [Vector2(980,1130),Vector2(9280,9450)]
const LAKE_VILLAGES := [Vector2(65,265),Vector2(4430,4680),Vector2(10000,10300)]
const COL_VILLAGES := [Vector2(65,265),Vector2(4920,5160),Vector2(9840,10050)]
const LAKE_WET := [Vector2(500,740),Vector2(9600,9790)]
const COL_WET := [Vector2(5400,5660),Vector2(10530,10710)]
# Physical sectors do not overlap (even in the wide terrain skirts); joining
# different sectors is an explicit stopped travel operation, never a physics seam.
const LAKE_ORIGIN := Vector3(3150,0,-2650)
const COL_ORIGIN := Vector3(-6200,0,3300)

static func spans(s: float, intervals: Array) -> bool:
	for span: Vector2 in intervals:
		if s >= span.x and s < span.y:
			return true
	return false

static func origin(id: String) -> Vector3:
	return LAKE_ORIGIN if id == "lago_bruma" else COL_ORIGIN

static func radius(id: String, a: float) -> float:
	# The basin rolls through two long headlands. The pass has a more lopsided
	# plan with shorter hairpin-like bends, without crossing its own centerline.
	if id == "lago_bruma":
		return 1270.0 + 120.0*cos(2*a) + 42.0*sin(3*a) + 27.0*cos(5*a) + 9.0*sin(13*a)
	return 1530.0 + 180.0*cos(2*a) + 75.0*sin(5*a) + 34.0*cos(9*a) + 10.0*sin(19*a)

static func altitude(id: String, a: float) -> float:
	if id == "lago_bruma":
		return 50.0+35.0*(1-cos(a-0.40))+13.0*(1-cos(2*a+0.20))+4.0*(1-cos(5*a))
	return 110.0+84.0*(1-cos(a-0.16))+25.0*(1-cos(3*a+0.20))+5.0*(1-cos(7*a-0.40))

static func gravel(id: String) -> Array:
	if id == "lago_bruma": return LAKE_GRAVEL
	if id == "col_vetro": return COL_GRAVEL
	return VAL_GRAVEL

static func pumps(id: String) -> Array:
	if id == "lago_bruma": return LAKE_PUMPS
	if id == "col_vetro": return COL_PUMPS
	return VAL_PUMPS

static func tunnels(id: String) -> Array:
	if id == "lago_bruma": return LAKE_TUNNELS
	if id == "col_vetro": return COL_TUNNELS
	return VAL_TUNNELS

static func gravel_offset(id: String,s: float) -> float:
	# sin² envelope gives a parallel tangent and zero radial velocity at
	# BOTH road junctions. Internal bends do not introduce discontinuities.
	var lake := id == "lago_bruma"
	for i in 2:
		var v: Vector2 = LAKE_GRAVEL[i] if lake else COL_GRAVEL[i]
		if s>v.x and s<v.y:
			var u := (s-v.x)/(v.y-v.x)
			var amp := (80.0 if i==0 else 64.0) if lake else (112.0 if i==0 else 82.0)
			return amp * pow(sin(PI*u),2) * (1.0+0.14*sin(TAU*2*u))
	return 0.0
