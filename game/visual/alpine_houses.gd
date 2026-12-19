extends RefCounted
## Original Val Sera Tyrolean chalet. Local X+ is the road-facing facade.
## All faces join the existing cell mesh. No nodes, RNG calls or collision edits.
const A = preload("res://alps.gd")
const PLAIN := 0
const STUCCO := 6
const TIMBER := 7
const ROOF := 8
const WOOD := Color("745446")
const DARK_WOOD := Color("493a33")
const TRIM := Color("9a7d60")
const STONE := Color("90897b")

var _mesh: RefCounted
var _frame: Transform3D
var _timber: Color
var _shutter: Color
var _material := 0

static func append_house(cell: RefCounted, s: float, x: float, wall: Color, roof: Color) -> void:
	var model := new()
	model._mesh = cell
	# Same origin and horizontal axes as the old 8 x 5.5 x 9 metre wall box.
	# Turning the model through 180 degrees exposes its front to either roadside.
	model._frame = Transform3D(Basis(Vector3.UP, s/A.R + (PI if x > 0 else 0.0)), A.point(s,x))
	model._timber = WOOD.lerp(roof,0.13)
	var accents := [Color("526557"), Color("75514b"), Color("485966")]
	# Station-derived variety; do not advance the cell RNG (traffic/solids).
	model._shutter = accents[posmod(roundi(s*0.2),3)]
	model._build(wall,roof)

func _tri(a: Vector3,b: Vector3,c: Vector3, outside: Vector3, tint: Color) -> void:
	if (b-a).cross(c-a).dot(outside)<0:
		_mesh.triangle(_frame*a,_frame*c,_frame*b,tint,float(_material))
	else:
		_mesh.triangle(_frame*a,_frame*b,_frame*c,tint,float(_material))

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,outside: Vector3,tint: Color) -> void:
	if (b-a).cross(c-a).dot(outside)<0:
		_mesh.quad(_frame*a,_frame*d,_frame*c,_frame*b,tint,float(_material))
	else:
		_mesh.quad(_frame*a,_frame*b,_frame*c,_frame*d,tint,float(_material))

# Rectangles on a facade at fixed X (u=local Z), or a gable at fixed Z (u=X).
func _face(end: bool, depth: float, u0: float, u1: float, low: float, high: float, tint: Color) -> void:
	if end:
		_quad(Vector3(u0,low,depth),Vector3(u0,high,depth),Vector3(u1,high,depth),
			Vector3(u1,low,depth),Vector3.BACK*signf(depth),tint)
	else:
		_quad(Vector3(depth,low,u0),Vector3(depth,high,u0),Vector3(depth,high,u1),
			Vector3(depth,low,u1),Vector3.RIGHT*signf(depth),tint)

func _walls(radius_x: float,radius_z: float,lo: float,hi: float,tint: Color) -> void:
	for sign_i in [-1.0,1.0]:
		_face(false,sign_i*radius_x,-radius_z,radius_z,lo,hi,tint)
		_face(true,sign_i*radius_z,-radius_x,radius_x,lo,hi,tint)

func _window(end: bool, depth: float, u: float,y: float, shutters: bool) -> void:
	var out := signf(depth)
	# Deep casing, opaque glass, sky-lit upper pane, paint mullion, proud sill.
	_face(end,depth+out*0.038,u-0.60,u+0.60,y,y+1.25,DARK_WOOD)
	_face(end,depth+out*0.052,u-0.48,u+0.48,y+0.09,y+1.14,Color("394952"))
	_face(end,depth+out*0.060,u-0.48,u+0.48,y+0.76,y+1.14,Color("667279"))
	_face(end,depth+out*0.070,u-0.035,u+0.035,y+0.09,y+1.14,TRIM)
	_face(end,depth+out*0.085,u-0.66,u+0.66,y-0.07,y+0.025,TRIM)
	if shutters:
		for v in [-0.84,0.84]:
			_face(end,depth+out*0.044,u+v-0.185,u+v+0.185,y+0.045,y+1.20,_shutter)
			_face(end,depth+out*0.056,u+v-0.18,u+v+0.18,y+0.26,y+0.31,DARK_WOOD)

func _gable_bar(z: float,a: Vector2,b: Vector2,w: float,tint: Color) -> void:
	var edge := (b-a).orthogonal().normalized()*w*0.5
	_quad(Vector3(a.x+edge.x,a.y+edge.y,z),Vector3(b.x+edge.x,b.y+edge.y,z),
		Vector3(b.x-edge.x,b.y-edge.y,z),Vector3(a.x-edge.x,a.y-edge.y,z),
		Vector3.BACK*signf(z),tint)

func _build(wall: Color,roof: Color) -> void:
	var paint := wall.lerp(Color("e0d6bf"),0.59)
	_set_material(STUCCO)
	_walls(4.0,4.5,-0.35,0.51,STONE)
	_walls(4.0,4.5,0.51,3.04,paint)
	_set_material(TIMBER)
	_walls(4.0,4.5,3.04,5.15,_timber)
	_walls(4.034,4.534,2.99,3.12,DARK_WOOD)
	for d in [-1,1]:
		var z := float(d)*4.5
		_tri(Vector3(-4,5.15,z),Vector3(0,7.36,z),Vector3(4,5.15,z),Vector3.BACK*d,_timber)
		_gable_bar(z*1.006,Vector2(0,5.1),Vector2(0,7.30),0.17,DARK_WOOD)
		for k in [-1,1]:
			_gable_bar(z*1.006,Vector2(k*2.65,5.17),Vector2(k*0.25,6.79),0.11,TRIM)
	# Continuous pitched roof, extended eaves and thin fascia instead of stacked boxes.
	for d in [-1,1]:
		var e := float(d)*5.02
		var p := Vector3(0,7.57,-5.16)
		var q := Vector3(e,4.80,-5.16)
		var r := Vector3(e,4.80,5.16)
		var t := Vector3(0,7.57,5.16)
		var drop := Vector3.DOWN*0.214
		_set_material(ROOF)
		_quad(p,q,r,t,Vector3.UP,roof.lerp(Color("626060"),0.15))
		_set_material(TIMBER)
		_quad(p+drop,t+drop,r+drop,q+drop,Vector3.DOWN,DARK_WOOD)
		_quad(q,r,r+drop,q+drop,Vector3.RIGHT*d,DARK_WOOD)
		_quad(p,q,q+drop,p+drop,Vector3.FORWARD,TRIM)
		_quad(r,t,t+drop,r+drop,Vector3.BACK,TRIM)
	_set_material(PLAIN)
	for v in [-2.76,2.76]:
		_window(false,4.0,v,0.96,true)
		_window(false,4.0,v*0.80,3.42,true)
		_window(false,-4.0,v,1.02,false)
	for d in [-1.0,1.0]:
		_window(true,d*4.5,-1.59,1.03,true)
		_window(true,d*4.5,1.59,3.49,true)
	# Oak entrance with actual jambs and a separate upper transom.
	_face(false,4.025,-0.83,0.83,0.07,2.47,STONE.darkened(0.2))
	_face(false,4.041,-0.64,0.64,0.07,2.31,DARK_WOOD)
	_face(false,4.055,-0.50,0.50,1.67,2.17,Color("53636a"))
	# An open timber balcony: deck, two end returns, and a shaped slat frieze.
	_set_material(TIMBER)
	_quad(Vector3(4,3.12,-3.5),Vector3(4.88,3.12,-3.5),Vector3(4.88,3.12,3.5),
		Vector3(4,3.12,3.5),Vector3.UP,_timber)
	_face(false,4.88,-3.5,3.5,2.96,3.12,DARK_WOOD)
	_face(false,4.87,-3.5,3.5,3.74,3.86,TRIM)
	for u in [-3.44,-2.58,-1.72,-0.86,0.0,0.86,1.72,2.58,3.44]:
		_face(false,4.86,u-0.055,u+0.055,3.09,3.76,_timber)
	for z in [-3.5,3.5]:
		_face(true,z,4.0,4.87,3.74,3.86,TRIM)
	# Tapered masonry chimney, flashing, flat cap. Fully integrated, no box calls.
	_set_material(STUCCO)
	_chimney(0.8,-1.7,6.54,8.12,0.35,0.30,STONE)
	_set_material(PLAIN)
	_chimney(0.8,-1.7,8.12,8.26,0.43,0.43,Color("5d5550"))
	_set_material(PLAIN)

func _chimney(cx: float,cz: float,base: float,top: float,b: float,t: float,tint: Color) -> void:
	var ring := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	for i in 4:
		var a: Vector2 = ring[i]
		var q: Vector2 = ring[(i+1)%4]
		_quad(Vector3(cx+a.x*b,base,cz+a.y*b),Vector3(cx+q.x*b,base,cz+q.y*b),
			Vector3(cx+q.x*t,top,cz+q.y*t),Vector3(cx+a.x*t,top,cz+a.y*t),
			Vector3(a.x+q.x,0,a.y+q.y),tint)
	_quad(Vector3(cx-t,top,cz-t),Vector3(cx+t,top,cz-t),Vector3(cx+t,top,cz+t),
		Vector3(cx-t,top,cz+t),Vector3.UP,tint)

func _set_material(value: int) -> void:
	_material = value
