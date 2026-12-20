extends RefCounted
## Original M3 mobile Kaveri coachwork. Must be called AFTER the production
## car is mounted. The active driver wheel remains the same animated node.
## No scripts run per frame; no lights, probes, colliders or screen reads.
const Hatch = preload("res://m91_hatch_shells.gd")
static var _rim: ArrayMesh
static var _trim: ArrayMesh
static var _stop_strip: ArrayMesh

static func install(road: Node3D) -> void:
	if not road.android_drive or road.selected_vehicle != "kaveri":
		return
	var exterior: Node3D = road.m91_exterior
	if not is_instance_valid(exterior) or exterior.has_node("AlpineCoachwork"):
		return
	if not _rim:
		_rim = _make_wheel()
		_trim = _make_exterior()
		_stop_strip = _make_stop_strip()
	# Hide only the two stock steering spokes: never touch the real dials,
	# wheel rotation, right door hinge, window slide, mirrors or road wheels.
	var wheel: MeshInstance3D = road.wheel
	for child in wheel.get_children():
		if child is MeshInstance3D:
			child.hide()
	wheel.mesh = _rim
	_part(exterior, "AlpineCoachwork", _trim)
	var strip := _part(exterior, "HighMountStopLight", _stop_strip)
	# This is the very same live material the physics tick writes for braking,
	# not a permanently illuminated red sticker. No extra per-frame callback.
	var stop_material: StandardMaterial3D = road.brake_lamps[0]
	stop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material_override = stop_material

static func _part(root: Node3D, title: String, mesh: ArrayMesh) -> MeshInstance3D:
	var geo := MeshInstance3D.new()
	geo.name = title
	geo.mesh = mesh
	geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(geo)
	return geo

static func _paint(roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metallic
	return mat

static func _surface(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st

static func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, color: Color, uv := Vector2.ZERO) -> void:
	st.set_normal(n)
	st.set_color(color)
	st.set_uv(uv)
	st.add_vertex(p)

static func _tri(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3, color: Color, out: Vector3) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared() < 0.00000000001: return
	n = n.normalized()
	if n.dot(out) < 0:
		var swap := b; b=c; c=swap; n=-n
	_vertex(st,a,n,color); _vertex(st,b,n,color); _vertex(st,c,n,color)

static func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color, n: Vector3) -> void:
	_tri(st,a,b,c,col,n); _tri(st,a,c,d,col,n)

# Stamped sections of variable thickness make the rear spoiler and bumper
# follow both the taper of the hatch and the light as the chase camera moves.
static func _make_exterior() -> ArrayMesh:
	var st := _surface(_paint(0.40,0.22))
	var graphite := Color("#303a3b")
	var rubber := Color("#202a2b")
	var titanium := Color("#829394")
	var orange := Color("#bd4525")
	# Roof inset uses the exact OEM loft, raised 4mm to avoid z-fighting.
	# Painted roof frame stays attached to the orange pillars.
	for z in 8:
		var u0 := lerpf(.035,.96,z/8.0); var u1 := lerpf(.035,.96,(z+1)/8.0)
		for x in 6:
			var l0 := lerpf(-.90,.90,x/6.0); var l1 := lerpf(-.90,.90,(x+1)/6.0)
			var lift := Vector3.UP * .004
			_quad(st,Hatch._roof(false,u0,l0)+lift,Hatch._roof(false,u1,l0)+lift,
					Hatch._roof(false,u1,l1)+lift,Hatch._roof(false,u0,l1)+lift, graphite, Vector3.UP)
	# A continuous, tapered roof lip seats on the actual C-pillar cap.
	# At its centre is one narrow, state-driven high-mounted stop strip.
	for i in 12:
		var p := _lip(-1.0 + i/6.0)
		var q := _lip(-1.0 + (i+1)/6.0)
		_quad(st,p[0],q[0],q[1],p[1],graphite,Vector3.UP)
		_quad(st,p[1],q[1],q[2],p[2],orange,Vector3.BACK)
		_quad(st,p[2],q[2],q[3],p[3],rubber,Vector3.DOWN)
	# Colour-keyed bumper seam, matte valance and a thin brushed skid edge:
	# broadly legible rear surfaces rather than lettering too small for 720p.
	for i in 14:
		var p := _bumper(-1.0 + i/7.0); var q := _bumper(-1.0+(i+1)/7.0)
		_quad(st,p[0],q[0],q[1],p[1],orange,Vector3.UP)
		_quad(st,p[1],q[1],q[2],p[2],graphite,Vector3.BACK)
		_quad(st,p[2],q[2],q[3],p[3],titanium if i in range(4,10) else rubber,Vector3.BACK)
		_quad(st,p[3],q[3],q[4],p[4],rubber,Vector3.DOWN)
	# Original double-peak enamel badge on the rear. It stands proud of the
	# tailgate stamping rather than hiding its plate or indicator lenses.
	var n := Vector3.BACK
	var z := .888
	_quad(st,Vector3(-.091,.730,z),Vector3(0,.776,z),Vector3(.091,.730,z),Vector3(0,.692,z),titanium,n)
	z += .002
	_quad(st,Vector3(-.064,.729,z),Vector3(0,.758,z),Vector3(.064,.729,z),Vector3(0,.706,z),rubber,n)
	var m := ArrayMesh.new()
	st.index(); st.commit(m)
	return m

static func _lip(x: float) -> PackedVector3Array:
	var at := Hatch._roof(false,1.0,x*.986)
	var d := 1.0 - pow(absf(x),4.0)
	return PackedVector3Array([at+Vector3(0,.008,-.065),
		at+Vector3(0,.006+.007*d,.012+.123*d),
		at+Vector3(0,-.005-.014*d,.012+.123*d),
		at+Vector3(0,-.008-.016*d,.002)])

static func _bumper(x: float) -> PackedVector3Array:
	var a := absf(x); var z := .899-.183*pow(a,3.0); var w := x*.786
	return PackedVector3Array([Vector3(w,.453-.021*a,z-.060),
		Vector3(w,.438-.015*a,z+.014),Vector3(w*.984,.336+.023*a,z+.026),
		Vector3(w*.975,.318+.022*a,z+.015),Vector3(w*.954,.302+.029*a,z-.041)])

static func _make_stop_strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := _lip(lerpf(-.31,.31,i/6.0))
		var b := _lip(lerpf(-.31,.31,(i+1)/6.0))
		var offset := Vector3.BACK*.002
		_quad(st,a[1].lerp(a[2],.25)+offset,b[1].lerp(b[2],.25)+offset,
				b[1].lerp(b[2],.78)+offset,a[1].lerp(a[2],.78)+offset,Color.WHITE,Vector3.BACK)
	st.index()
	return st.commit()

static func _make_wheel() -> ArrayMesh:
	var rubber_mat := _paint(.78,.04)
	# Tiny seamless fixed grip-grain tile, original/no downloads; mipmaps
	# prevent its stipple from shimmering as the driver's view changes.
	var grain := Image.create(32,32,false,Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var n := (x * 1367 + y * 4783 + x*y*573 + x*x*17 + y*y*91) & 255
			var v := .84 + float(n)/255.0*.16
			grain.set_pixel(x,y,Color(v,v,v))
	grain.generate_mipmaps()
	rubber_mat.albedo_texture = ImageTexture.create_from_image(grain)
	var leather := _surface(rubber_mat)
	var detail := _surface(_paint(.43,.33))
	const SLICES := 48
	const EDGES := 8
	for i in SLICES:
		var a := TAU*i/SLICES; var b := TAU*(i+1)/SLICES
		var datum := i in [35,36] # amber centre mark at twelve o'clock
		var col := Color("#df9c54") if datum else Color("#3b4342")
		for j in EDGES:
			var c := TAU*j/EDGES; var d := TAU*(j+1)/EDGES
			# Front face convention: cross(p3-p1,p2-p1) points outward.
			for pair in [Vector2(a,c),Vector2(b,d),Vector2(a,d),Vector2(a,c),Vector2(b,c),Vector2(b,d)]:
				var t: float=pair.x; var r: float=pair.y
				var radial := Vector3(cos(t),0,sin(t))
				var tube := .014+.005*pow(absf(cos(t)),6.0)
				var centre := radial*.166
				# Subtle flat-bottom shape without changing rack travel/radius.
				centre.z -= .010*pow(maxf(0.0,sin(t)),6.0)
				var normal := (radial*cos(r)+Vector3.UP*sin(r)).normalized()
				_vertex(leather,centre+normal*tube,normal,col,Vector2(t/TAU*19,r/TAU*1.4))
	# A rounded triangular padded hub rises toward the driver. Angled spokes
	# flow into the hip of the hub, not through its face or the gauge aperture.
	var points := PackedVector2Array([Vector2(-.069,-.034),Vector2(-.047,-.047),Vector2(.047,-.047),
		Vector2(.069,-.034),Vector2(.067,.004),Vector2(.027,.045),Vector2(0,.056),Vector2(-.027,.045),Vector2(-.067,.004)])
	for i in points.size():
		var p := points[i]; var q := points[(i+1)%points.size()]
		var a := Vector3(p.x,.018,p.y); var b := Vector3(q.x,.018,q.y)
		var c := Vector3(p.x*.80,.032,p.y*.80); var d := Vector3(q.x*.80,.032,q.y*.80)
		_quad(detail,a,b,d,c,Color("#3a4647"),Vector3(p.x,.1,p.y))
		_tri(detail,c,d,Vector3(0,.036,0),Color("#354143"),Vector3.UP)
	for s in [-1.0,1.0]:
		_quad(detail,Vector3(s*.042,.016,-.026),Vector3(s*.160,.006,-.034),
				Vector3(s*.160,.006,-.006),Vector3(s*.049,.018,.011),Color("#9ba7a6"),Vector3.UP)
		_quad(detail,Vector3(s*.045,.021,-.016),Vector3(s*.141,.009,-.026),
				Vector3(s*.136,.013,-.014),Vector3(s*.048,.021,-.001),Color("#364345"),Vector3.UP)
	_quad(detail,Vector3(-.024,.016,.029),Vector3(.024,.016,.029),
			Vector3(.014,.008,.151),Vector3(-.014,.008,.151),Color("#7c8989"),Vector3.UP)
	# A small original metal lozenge ties the wheel to the rear badge.
	_quad(detail,Vector3(-.021,.038,0),Vector3(0,.038,-.011),Vector3(.021,.038,0),
			Vector3(0,.038,.011),Color("#cfb895"),Vector3.UP)
	var mesh := ArrayMesh.new()
	for st in [leather,detail]:
		st.index(); st.commit(mesh)
	return mesh
