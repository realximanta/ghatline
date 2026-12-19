extends Node3D
## Val Sera roadside furniture. Geometry is local +Z facing the approach.
## Every post is one draw surface. Identical signs (including phase) share Meshes.
const Alps = preload("res://alps.gd")
const SHOULDER := 6.15
const FACE_HEIGHT := 2.18
const RED := Color("#cb202e")
const PAPER := Color("#fff8e8")
const INK := Color("#172127")
const FRAME := Color("#6b797c")
const METAL := Color("#879195")
const SIGNAL := Color("#1c2426")
const TINTS := {"red":Color("#ff3430"),"amber":Color("#ffd053"),"green":Color("#3df798")}
const DARK := {"red":Color("#441b1f"),"amber":Color("#44351e"),"green":Color("#17392d")}
const DIGITS := ["abcdef","bc","abdeg","abcdg","bcfg","acdfg","acdefg","abc","abcdefg","abcdfg"]
const SEGMENTS := {"a":[Vector2(-0.45,0.85),Vector2(0.45,0.85)],
	"b":[Vector2(0.45,0.80),Vector2(0.45,0.06)],"c":[Vector2(0.45,-0.06),Vector2(0.45,-0.80)],
	"d":[Vector2(-0.45,-0.85),Vector2(0.45,-0.85)],"e":[Vector2(-0.45,-0.80),Vector2(-0.45,-0.06)],
	"f":[Vector2(-0.45,0.06),Vector2(-0.45,0.80)],"g":[Vector2(-0.45,0),Vector2(0.45,0)]}
const STOP_LETTERS := [
	[Vector2(0.85,1),Vector2(0.13,1),Vector2(0.03,0.86),Vector2(0.03,0.62),Vector2(0.88,0.40),Vector2(0.88,0.15),Vector2(0.74,0),Vector2(0.03,0)],
	[Vector2(0,1),Vector2(0.90,1)], [Vector2(0.45,1),Vector2(0.45,0)],
	[Vector2(0.15,1),Vector2(0.75,1),Vector2(0.90,0.84),Vector2(0.90,0.15),Vector2(0.75,0),Vector2(0.15,0),Vector2(0,0.15),Vector2(0,0.84),Vector2(0.15,1)],
	[Vector2(0,0),Vector2(0,1),Vector2(0.68,1),Vector2(0.87,0.85),Vector2(0.87,0.63),Vector2(0.70,0.49),Vector2(0,0.49)]]

var _cache: Dictionary = {}
var _signal_groups := [[],[]]
var _phases := ["",""]
var _material := StandardMaterial3D.new()

func _init() -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED

# Junction anchors specify world travel vectors; speed rules specify signed
# mainline travel directions. Braking rules and graphics have one data source.
func configure(junction_anchors: Array, speed_posts: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_signal_groups = [[],[]]
	_phases = ["",""]
	for anchor in junction_anchors:
		var kind := String(anchor.kind)
		if kind not in ["stop","yield","junction","priority","signal_main","signal_side"]:
			continue
		_install(kind,0,Alps.point(float(anchor.station),float(anchor.lateral)),anchor.direction)
	for post in speed_posts:
		var station := float(post.station)
		var direction := int(post.direction)
		var limit := int(post.limit)
		if direction not in [-1,1] or limit < 1 or limit > 199:
			continue
		var forward := Vector3.FORWARD.rotated(Vector3.UP,Alps.heading(station))*direction
		_install("speed",limit,Alps.point(station,SHOULDER*direction),forward)
	update_signals("red","red")

func _install(kind: String, limit: int, at: Vector3, travel: Vector3) -> void:
	var flat := Vector3(travel.x,0,travel.z)
	if flat.is_zero_approx():
		return
	var m := MeshInstance3D.new()
	var is_signal := kind.begins_with("signal_")
	m.mesh = _mesh_for("signal" if is_signal else kind,limit,"red")
	m.name = "%s_%s" % [kind, get_child_count()]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 260.0
	m.visibility_range_end_margin = 18.0
	m.transform = Transform3D(Basis.looking_at(flat.normalized(),Vector3.UP),at)
	add_child(m)
	if is_signal:
		_signal_groups[1 if kind=="signal_side" else 0].append(m)

# Use junctions.gd's simulation phases so red-light rules and light faces agree.
func update_signals(main_phase: String, side_phase: String) -> void:
	_set_phase(0,main_phase)
	_set_phase(1,side_phase)

func _set_phase(group: int, requested: String) -> void:
	var phase := requested if TINTS.has(requested) else "red"
	if _phases[group]==phase:
		return
	_phases[group] = phase
	if _signal_groups[group].is_empty():
		return
	var mesh := _mesh_for("signal",0,phase)
	for m in _signal_groups[group]:
		m.mesh = mesh

func _mesh_for(kind: String, limit: int, phase: String) -> ArrayMesh:
	var key := "%s/%s/%s" % [kind,limit,phase if kind=="signal" else ""]
	if _cache.has(key):
		return _cache[key]
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	g.set_material(_material)
	# The backing is opaque grey; drivers approaching from behind don't see
	# backward text. Signs don't need fonts, textures or online resources.
	var c := Vector2(0,FACE_HEIGHT)
	_box(g,Vector3(0,1.05,-0.095),Vector3(0.095,2.10,0.09),METAL)
	match kind:
		"speed":
			_plate(g,_polygon(c,0.71,24),RED)
			_fill(g,_polygon(c,0.555,24),0.012,PAPER)
			var digits := str(limit)
			var size := 0.235 if digits.length()<=2 else 0.175
			var gap := size*1.37
			for i in digits.length():
				var centre := c + Vector2((i-(digits.length()-1)*0.5)*gap,0)
				var segments: String = DIGITS[int(digits.substr(i,1))]
				for piece in segments:
					var points: Array = SEGMENTS[piece]
					_line(g,centre+points[0]*size,centre+points[1]*size,size*0.20,0.023,INK)
		"stop":
			_plate(g,_polygon(c,0.76,8,PI/8),PAPER)
			_fill(g,_polygon(c,0.70,8,PI/8),0.012,RED)
			var columns := [0,1,1,2,3]
			for i in STOP_LETTERS.size():
				var origin := c+Vector2(-0.52+0.273*columns[i],-0.16)
				var strokes: Array = STOP_LETTERS[i]
				for j in range(1,strokes.size()):
					_line(g,origin+strokes[j-1]*Vector2(0.21,0.32),origin+strokes[j]*Vector2(0.21,0.32),0.044,0.024,PAPER)
		"yield":
			_plate(g,_polygon(c,0.86,3,-PI/2),RED)
			_fill(g,_polygon(c,0.63,3,-PI/2),0.012,PAPER)
		"junction":
			_plate(g,_polygon(c,0.88,3,PI/2),RED)
			_fill(g,_polygon(c,0.65,3,PI/2),0.012,PAPER)
			_line(g,c+Vector2(0,-0.22),c+Vector2(0,0.30),0.09,0.024,INK)
			_line(g,c+Vector2(-0.20,-0.02),c+Vector2(0.20,-0.02),0.085,0.024,INK)
		"priority":
			_plate(g,_polygon(c,0.70,4),PAPER)
			_fill(g,_polygon(c,0.54,4),0.012,Color("#ffcf48"))
		"signal":
			_box(g,Vector3(0,FACE_HEIGHT+0.12,0),Vector3(0.61,1.57,0.25),SIGNAL)
			var y := FACE_HEIGHT+0.60
			for light in ["red","amber","green"]:
				var centre := Vector2(0,y)
				_fill(g,_polygon(centre,0.222,16),0.132,FRAME)
				_fill(g,_polygon(centre,0.182,16),0.143,TINTS[light] if phase==light else DARK[light])
				y -= 0.48
	var mesh := g.commit()
	_cache[key]=mesh
	return mesh

func _polygon(c: Vector2,r: float,n: int,angle:=0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(c+Vector2.from_angle(angle+TAU*i/n)*r)
	return p

func _triangle(g: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	for v in [a,b,c]:
		g.set_color(tint)
		g.add_vertex(v)

func _fill(g: SurfaceTool,poly: PackedVector2Array,z: float,tint: Color) -> void:
	var a := Vector3(poly[0].x,poly[0].y,z)
	for i in range(1,poly.size()-1):
		_triangle(g,a,Vector3(poly[i].x,poly[i].y,z),Vector3(poly[i+1].x,poly[i+1].y,z),tint)

func _line(g: SurfaceTool,a: Vector2,b: Vector2,width: float,z: float,tint: Color) -> void:
	var v := (b-a).normalized()
	var n := Vector2(-v.y,v.x)*width*0.5
	var cap := v*width*0.22
	_fill(g,PackedVector2Array([a-cap+n,b+cap+n,b+cap-n,a-cap-n]),z,tint)

func _plate(g: SurfaceTool,shape: PackedVector2Array,tint: Color) -> void:
	_fill(g,shape,-0.05,FRAME)
	_fill(g,shape,0.0,tint)
	for i in shape.size():
		var p := shape[i]
		var q := shape[(i+1)%shape.size()]
		var a := Vector3(p.x,p.y,-0.05)
		var b := Vector3(q.x,q.y,-0.05)
		var c := Vector3(q.x,q.y,0)
		var d := Vector3(p.x,p.y,0)
		_triangle(g,a,b,c,FRAME)
		_triangle(g,a,c,d,FRAME)

func _box(g: SurfaceTool,c: Vector3,s: Vector3,tint: Color) -> void:
	var p := PackedVector3Array()
	for bits in 8:
		p.append(c+s*Vector3(1 if bits&1 else -1,1 if bits&2 else -1,1 if bits&4 else -1)*0.5)
	for face in [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]:
		_triangle(g,p[face[0]],p[face[1]],p[face[2]],tint)
		_triangle(g,p[face[0]],p[face[2]],p[face[3]],tint)
