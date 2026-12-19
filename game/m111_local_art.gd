extends RefCounted
## Original M11.1 landmarks. All faces are appended to the existing opaque
## streamed surface. No resources, physics proxies, RNG or render-thread calls.
const A = preload("res://alps.gd")
const SLATE := Color("485964")
const TIMBER := Color("675044")
const STONE := Color("96968b")
const LIME := Color("d8cbb4")
const COPPER := Color("867965")
const TILE := Color("98634d")

var cell
var place: Transform3D

static func append_at(out,s:int,reservoir_level:float) -> void:
	var lake:= A.region_id=="lago_bruma"
	if not lake and A.region_id!="col_vetro": return
	# Negative offsets beyond 29 m keep monuments entirely outside the
	# traversable corridor, including the widest point of each foundation.
	if (lake and s in [160,4550]) or (not lake and s in [160,5030,9900]):
		var art := new()
		art.cell=out
		# Place the foundation into the actual bank (existing worker samples).
		var inner:Vector3=out.ground(s,-1,1)
		var outer:Vector3=out.ground(s,-1,2)
		var anchor:=inner.lerp(outer,(41.0-30.0)/(56.0-30.0))
		var scale_factor:=1.0 if (s==160 and lake) or (s==5030 and not lake) else 0.86
		art.place=Transform3D(Basis(Vector3.UP,s/A.R+(0.18 if lake else -0.17))
			.scaled_local(Vector3.ONE*scale_factor), anchor)
		if lake: art._campanile()
		else: art._hayloft()
	elif lake and s==1230:
		# Moored on the reservoir, outside the bridge's walk/drive limits.
		var skiff:=new()
		skiff.cell=out
		var berth:=A.point(s,-34)
		berth.y=reservoir_level
		skiff.place=Transform3D(Basis(Vector3.UP,s/A.R+0.46),berth)
		skiff._skiff()
	elif (lake and s in [760,6900]) or (not lake and s in [500,6880]):
		var art:=new()
		art.cell=out
		art.place=Transform3D(Basis(Vector3.UP,s/A.R),A.point(s,16))
		art._pump_fascia(lake)
	elif (lake and s==8100) or (not lake and s==8540):
		var art:=new()
		art.cell=out
		art.place=Transform3D(Basis(Vector3.UP,(s+4.1)/A.R),A.point(s+4.1,A.spur(s)+14.2))
		art._viewfinder(lake)

func _tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,material:=0) -> void:
	cell.triangle(place*a,place*b,place*c,tint,float(material))

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,material:=0) -> void:
	cell.quad(place*a,place*b,place*c,place*d,tint,float(material))

# Rectangular tapered frustum; no hidden bottom. Top is optional where the next
# course covers it. Re-used for masonry, roof flashings and the bell piers.
func _course(base:Vector3, x0:float, z0:float, x1:float, z1:float, h:float,
		tint:Color, material:int, lid:=false) -> void:
	var lo:=[Vector3(-x0,0,-z0),Vector3(x0,0,-z0),Vector3(x0,0,z0),Vector3(-x0,0,z0)]
	var hi:=[Vector3(-x1,h,-z1),Vector3(x1,h,-z1),Vector3(x1,h,z1),Vector3(-x1,h,z1)]
	for i in 4:
		var n:=(i+1)%4
		_quad(base+lo[i],base+hi[i],base+hi[n],base+lo[n],tint,material)
	if lid: _quad(base+hi[0],base+hi[3],base+hi[2],base+hi[1],tint,material)

# An arched, recessed window painted proud of its stonework. Dark panes rather
# than transparency; the actual upper belfry is open between four corner piers.
func _arch(x:float,z:float,w:float,y:float,h:float,tint:Color) -> void:
	var foot:=Vector3(x,y,z)
	_quad(foot+Vector3(0,0,-w),foot+Vector3(0,h,-w),foot+Vector3(0,h,w),foot+Vector3(0,0,w),tint)
	var shoulder:=foot+Vector3.UP*h
	for i in 6:
		var angle:=PI*i/6.0
		var next:=PI*(i+1)/6.0
		_tri(shoulder,shoulder+Vector3(0,sin(angle)*w,cos(angle)*w),
			shoulder+Vector3(0,sin(next)*w,cos(next)*w),tint)

func _campanile() -> void:
	_course(Vector3(0,-1.7,0),2.75,2.75,2.58,2.58,3.2,STONE,4)
	_course(Vector3(0,1.5,0),2.54,2.54,2.54,2.54,7.45,LIME,6)
	_course(Vector3(0,8.95,0),2.71,2.71,2.80,2.80,0.32,STONE,4,true)
	for side:float in [-1.0,1.0]:
		# Skinny arched vents underneath the real open belfry.
		for z in [-0.53,0.53]:
			_arch(side*2.55,z,0.34,5.85,1.12,STONE)
			_arch(side*2.57,z,0.23,5.91,1.04,Color("464947"))
		for z in [-1.94,1.94]:
			_course(Vector3(side*1.94,9.27,z),0.55,0.55,0.43,0.43,2.42,LIME,6)
	_course(Vector3(0,11.69,0),2.55,2.55,2.78,2.78,.32,STONE,4,true)
	# Silhouette of a flared bronze bell hanging in the air gap.
	for i in 8:
		var a:=TAU*i/8.0
		var b:=TAU*(i+1)/8.0
		var da:=Vector3(cos(a),0,sin(a)); var db:=Vector3(cos(b),0,sin(b))
		_quad(da*0.77+Vector3.UP*9.82,db*0.77+Vector3.UP*9.82,db*0.43+Vector3.UP*10.32,da*0.43+Vector3.UP*10.32,COPPER)
		_quad(da*0.43+Vector3.UP*10.32,db*0.43+Vector3.UP*10.32,db*0.27+Vector3.UP*10.93,da*0.27+Vector3.UP*10.93,COPPER)
	_course(Vector3(0,10.91,0),0.10,0.10,0.10,0.10,0.78,TIMBER,7)
	_course(Vector3(0,12.01,0),3.18,3.18,.41,.41,3.12,TILE,8,true)
	_course(Vector3(0,15.13,0),.23,.23,.08,.08,.77,COPPER,0,true)

func _hayloft() -> void:
	# Dry-stone winter store, with an airy larch upper storey and broad,
	# steep gable. Keeping the base buried stops sloped ground showing gaps.
	_course(Vector3(0,-2.6,0),4.18,6.02,3.90,5.78,5.20,STONE,4,true)
	_course(Vector3(0,2.6,0),4.06,5.94,4.06,5.94,.32,TIMBER,7,true)
	for side:float in [-1.0,1.0]:
		for z in [-5.57,-1.86,1.86,5.57]:
			_course(Vector3(side*3.67,2.92,z),.18,.18,.18,.18,2.77,TIMBER,7)
		for i in 4:
			var y:=3.07+i*.53
			_quad(Vector3(side*3.87,y,-5.66),Vector3(side*3.87,y+.28,-5.66),
				Vector3(side*3.87,y+.28,5.66),Vector3(side*3.87,y,5.66),Color("87705a"),7)
		var edge:=side*4.82
		_quad(Vector3(0,8.88,-6.58),Vector3(edge,5.30,-6.58),Vector3(edge,5.30,6.58),Vector3(0,8.88,6.58),SLATE,8)
		_quad(Vector3(edge,5.30,-6.58),Vector3(edge,5.07,-6.58),Vector3(edge,5.07,6.58),Vector3(edge,5.30,6.58),TIMBER,7)
		var gz:=side*5.66
		_tri(Vector3(-3.9,5.60,gz),Vector3(0,8.49,gz),Vector3(3.9,5.60,gz),TIMBER,7)
		_arch(3.94*side,0,0.65,0.43,1.26,Color("414343"))

func _skiff() -> void:
	# Real open hull: its port/starboard sides flare towards the gunwales and
	# meet at a tapered bow. Seats span the inside; no material transparency.
	var rim:=[Vector3(0,.53,-2.65),Vector3(.71,.42,-1.02),Vector3(.78,.39,.77),
		Vector3(.56,.37,2.05),Vector3(-.56,.37,2.05),Vector3(-.78,.39,.77),Vector3(-.71,.42,-1.02)]
	for i in rim.size():
		var j:=(i+1)%rim.size()
		var a:Vector3=rim[i]; var b:Vector3=rim[j]
		var c:=Vector3(b.x*.61,0.025,b.z*.89); var d:=Vector3(a.x*.61,0.025,a.z*.89)
		_quad(a,b,c,d,Color("805448"),7)
		_quad(a,Vector3(a.x*.96,a.y+.04,a.z*.98),Vector3(b.x*.96,b.y+.04,b.z*.98),b,Color("d2ba8e"))
		_tri(Vector3(0,.035,0),c,d,Color("625e4e"))
	for z in [-.59,.78]:
		_quad(Vector3(-.67,.30,z),Vector3(.67,.30,z),Vector3(.67,.30,z+.24),Vector3(-.67,.30,z+.24),Color("b79e75"),7)
	_course(Vector3(1.15,-.80,1.57),.12,.12,.11,.11,1.80,Color("70634e"),7,true)

func _pump_fascia(lake:bool) -> void:
	# Original regional trim fitted to the perimeter of the M11 pump canopy.
	# Both long faces and ends share the existing canopy footprint at 5m high.
	var enamel:=Color("456e68") if lake else Color("785748")
	for side:float in [-1.0,1.0]:
		var x:=side*7.06
		var z:=side*11.06
		_quad(Vector3(x,5.13,-11.04),Vector3(x,5.59,-11.04),Vector3(x,5.59,11.04),Vector3(x,5.13,11.04),enamel)
		_quad(Vector3(-7.04,5.13,z),Vector3(-7.04,5.59,z),Vector3(7.04,5.59,z),Vector3(7.04,5.13,z),enamel)
		# Enamel ridge motif is large enough to read without text at speed.
		for j in 3:
			var u:=-2.4+1.28*j
			_tri(Vector3(u,5.19,z*1.001),Vector3(u+.67,5.54,z*1.001),
				Vector3(u+1.32,5.19,z*1.001),Color("eadfbe"))

func _viewfinder(lake:bool) -> void:
	# Enamel topographic plaque mounted directly on the existing lookout sign.
	var paper:=Color("cbbf98")
	var ink:=Color("53685b") if lake else Color("6c6b65")
	for side:float in [-1.0,1.0]:
		var z:=side*0.073
		_quad(Vector3(-.73,2.00,z),Vector3(-.73,2.45,z),Vector3(.73,2.45,z),Vector3(.73,2.00,z),paper)
		for j in 3:
			var u:=-.68+.36*j
			_tri(Vector3(u,2.047,z*1.10),Vector3(u+.22,2.23+.06*(j%2),z*1.10),Vector3(u+.47,2.047,z*1.10),ink)
