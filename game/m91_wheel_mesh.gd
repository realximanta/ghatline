extends RefCounted
## Original M9.1 wheel tooling. All coordinates are metres; Y is the existing
## spinning axle. Each profile/size shares its geometry between front and rear.
## Actual voids between the spokes expose a recessed rotor and a dark barrel.
## Three opaque Compatibility materials. No textures, lights or per-frame work.
const SEGMENTS := 32
const WIDTH := {"kaveri":0.190, "nilgiri":0.215, "satpura":0.245, "konkan":0.205}
static var _meshes: Dictionary = {}
static var _materials: Array = []

static func width_for(id: String) -> float:
	return WIDTH.get(id, WIDTH.kaveri)

static func mesh_for(id: String, radius_m: float, width_m: float, side: int) -> ArrayMesh:
	assert(WIDTH.has(id) and radius_m > 0 and width_m > 0 and absi(side) == 1)
	var key := "%s:%0.6f:%0.6f:%d" % [id,radius_m,width_m,side]
	if _meshes.has(key):
		return _meshes[key]
	var geometry := _build(id,radius_m,width_m,-float(side))
	_meshes[key] = geometry
	return geometry

static func _surface(which: int) -> SurfaceTool:
	if _materials.is_empty():
		for pair in [[0.98,0.0],[0.39,0.53],[0.65,0.33]]:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = pair[0]
			mat.metallic = pair[1]
			_materials.append(mat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_materials[which])
	return st

static func _p(r: float, angle: float, y: float, face: float) -> Vector3:
	return Vector3(cos(angle)*r,face*y,sin(angle)*r)

static func _normal(slope: Vector2, angle: float, face: float) -> Vector3:
	return _p(slope.y,angle,-slope.x,face).normalized()

static func _vertex(st: SurfaceTool,p: Vector3,n: Vector3,c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)

static func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,
	na: Vector3,nb: Vector3,nc: Vector3,col: Color) -> void:
	var cross := (b-a).cross(c-a)
	if cross.length_squared() < 1e-17:
		return
	_vertex(st,a,na,col)
	# Godot front-face winding is clockwise; maintain outward normals on both sides.
	if cross.dot(na+nb+nc) < 0:
		_vertex(st,b,nb,col)
		_vertex(st,c,nc,col)
	else:
		_vertex(st,c,nc,col)
		_vertex(st,b,nb,col)

static func _flat(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,
	outward: Vector3,col: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.dot(outward) < 0:
		n = -n
	_tri(st,a,b,c,n,n,n,col)
	_tri(st,a,c,d,n,n,n,col)

# Spin a cross-section. (radius, axial height) points trace a smooth shoulder or
# a hard machined/pressed rim. Opposite winding gives the same physical tyre.
static func _lathe(st: SurfaceTool,loop: Array[Vector2],face: float,col: Color,
	smooth_profile: bool = false, count: int = SEGMENTS) -> void:
	for j in range(loop.size()-1):
		var d := (loop[j+1]-loop[j]).normalized()
		var t0 := d
		var t1 := d
		if smooth_profile and j>0:
			t0 = ((loop[j]-loop[j-1]).normalized()+d).normalized()
		if smooth_profile and j+2<loop.size():
			t1 = ((loop[j+2]-loop[j+1]).normalized()+d).normalized()
		for k in count:
			var a := TAU*float(k)/count
			var b := TAU*float((k+1)%count)/count
			var v0 := _p(loop[j].x,a,loop[j].y,face)
			var v1 := _p(loop[j].x,b,loop[j].y,face)
			var v2 := _p(loop[j+1].x,b,loop[j+1].y,face)
			var v3 := _p(loop[j+1].x,a,loop[j+1].y,face)
			var n0 := _normal(t0,a,face)
			var n1 := _normal(t0,b,face)
			var n2 := _normal(t1,b,face)
			var n3 := _normal(t1,a,face)
			_tri(st,v0,v1,v2,n0,n1,n2,col)
			_tri(st,v0,v2,v3,n0,n2,n3,col)

# Connecting bridge with raised outer lip and bevelled flanks. Small sweeps in
# the outer angle differentiate forged, pressed, split and utility rim designs.
static func _rib(st: SurfaceTool,face: float,ri: float,ro: float,a: float,b: float,
	wi: float,wo: float,yi: float,yo: float,depth: float,col: Color) -> void:
	var top := [
		_p(ri,a-wi,yi,face),_p(ro,b-wo,yo,face),
		_p(ro,b+wo,yo,face),_p(ri,a+wi,yi,face)]
	var bottom := [
		_p(ri,a-wi*1.18,yi-depth,face),_p(ro,b-wo*1.18,yo-depth,face),
		_p(ro,b+wo*1.18,yo-depth,face),_p(ri,a+wi*1.18,yi-depth,face)]
	var centre: Vector3 = (top[0]+top[1]+top[2]+top[3])*0.25
	_flat(st,top[0],top[1],top[2],top[3],Vector3.UP*face,col)
	_flat(st,bottom[0],bottom[1],bottom[2],bottom[3],Vector3.DOWN*face,col.darkened(0.28))
	for i in 4:
		var j := (i+1)%4
		_flat(st,top[i],bottom[i],bottom[j],top[j],
			(top[i]+top[j])*0.5-centre,col.darkened(0.26))

# Real lug heads, low-sided, with a modest radial bevel on the visible face.
static func _nut(st: SurfaceTool,face: float,c: Vector3,r: float,dep: float) -> void:
	var col := Color("abb4b8")
	for i in 6:
		var a := TAU*i/6.0
		var b := TAU*((i+1)%6)/6.0
		var p0 := c+_p(r,a,-dep,face)
		var p1 := c+_p(r,b,-dep,face)
		var p2 := c+_p(r*0.84,b,0.0,face)
		var p3 := c+_p(r*0.84,a,0.0,face)
		_flat(st,p0,p1,p2,p3,_p(1.0,(a+b)*0.5,0,face) if i<5 else _p(1.0,(a+b+TAU)*0.5,0,face),col.darkened(0.20))
		var normal := Vector3.UP*face
		_tri(st,c,p2,p3,normal,normal,normal,col)

static func _build(id: String,r: float,w: float,face: float) -> ArrayMesh:
	var tyre := _surface(0)
	var alloy := _surface(1)
	var metal := _surface(2)
	var hw := w*0.5
	var rim_ratio: float = {"kaveri":0.642,"nilgiri":0.683,"satpura":0.58,"konkan":0.710}[id]
	var rr := r*rim_ratio
	var sidewall := Color("282b2e")
	var tread := Color("242729")
	var rim_col: Color = {"kaveri":Color("8d9699"),"nilgiri":Color("afb8b7"),
		"satpura":Color("969b8f"),"konkan":Color("bcc3c5")}[id]
	# Bead to bead across both rounded shoulders. Channels are actual recesses;
	# retain the specified rolling radius instead of extending fake knobs past it.
	var tyre_profile: Array[Vector2] = [
		Vector2(rr,-hw*0.78),Vector2(r*0.84,-hw),Vector2(r*0.94,-hw*0.94),
		Vector2(r*0.987,-hw*0.80),Vector2(r,-hw*0.60),Vector2(r,-hw*0.43),
		Vector2(r*0.981,-hw*0.38),Vector2(r,-hw*0.32),Vector2(r,hw*0.32),
		Vector2(r*0.981,hw*0.38),Vector2(r,hw*0.43),Vector2(r,hw*0.60),
		Vector2(r*0.987,hw*0.80),Vector2(r*0.94,hw*0.94),Vector2(r*0.84,hw),
		Vector2(rr,hw*0.78)]
	_lathe(tyre,tyre_profile,face,sidewall,true)
	# Shallow alternating sipes are part of the same rubber mesh. Their tips lie
	# at the existing shoulder vertices, avoiding coplanar strips or extra radius.
	for i in SEGMENTS:
		var a := TAU*i/SEGMENTS
		for flank in [-1.0,1.0]:
			var skew: float = 0.077*flank if id!="satpura" else 0.117*flank
			var iw := 0.018 if id!="satpura" else 0.032
			var p0 := _p(r*0.9996,a-iw,hw*0.56*flank,face)
			var p1 := _p(r*0.9915,a+skew-iw,hw*0.812*flank,face)
			var p2 := _p(r*0.9915,a+skew+iw,hw*0.812*flank,face)
			var p3 := _p(r*0.9996,a+iw,hw*0.56*flank,face)
			_flat(tyre,p0,p1,p2,p3,_p(1,a,0.3*flank,face),tread.darkened(0.28))
	# Open barrel, inset annular brake rotor, flange, centre hub and polished lip.
	_lathe(metal,[Vector2(rr*0.94,hw*0.83),Vector2(rr*0.96,-hw*0.75),
		Vector2(rr*1.01,-hw*0.77),Vector2(rr*1.01,hw*0.76)],face,Color("42494c"))
	_lathe(metal,[Vector2(rr*0.86,hw*0.17),Vector2(rr*0.86,hw*0.245),
		Vector2(rr*0.40,hw*0.245),Vector2(rr*0.39,hw*0.13)],face,Color("727577"))
	_lathe(alloy,[Vector2(rr*1.02,hw*0.73),Vector2(rr*1.028,hw*0.84),
		Vector2(rr*0.979,hw*0.91),Vector2(rr*0.935,hw*0.88),
		Vector2(rr*0.91,hw*0.68)],face,rim_col)
	_lathe(alloy,[Vector2(rr*0.36,hw*0.27),Vector2(rr*0.368,hw*0.61),
		Vector2(rr*0.29,hw*0.72),Vector2(0,hw*0.72)],face,rim_col.darkened(0.14),false,24)
	_lathe(metal,[Vector2(rr*0.15,hw*0.72),Vector2(rr*0.15,hw*0.77),
		Vector2(rr*0.115,hw*0.81),Vector2(0,hw*0.81)],face,Color("4e5558"),false,16)
	var arms: int = {"kaveri":10,"nilgiri":5,"satpura":6,"konkan":7}[id]
	var lugs: int = {"kaveri":4,"nilgiri":5,"satpura":6,"konkan":5}[id]
	for i in arms:
		var angle := TAU*i/arms
		match id:
			"nilgiri":
				_rib(alloy,face,rr*0.32,rr*0.64,angle,angle,0.21,0.105,hw*0.57,hw*0.67,hw*0.14,rim_col)
				for split in [-1.0,1.0]:
					_rib(alloy,face,rr*0.60,rr*0.955,angle+0.037*split,
						angle+0.19*split,0.077,0.065,hw*0.65,hw*0.846,hw*0.15,rim_col)
			"konkan":
				_rib(alloy,face,rr*0.31,rr*0.955,angle,angle+0.245,0.185,0.064,hw*0.57,hw*0.85,hw*0.16,rim_col)
			"satpura":
				_rib(alloy,face,rr*0.31,rr*0.951,angle,angle,0.32,0.19,hw*0.57,hw*0.81,hw*0.25,rim_col)
			_:
				_rib(alloy,face,rr*0.32,rr*0.956,angle,angle+0.06,0.248,0.145,hw*0.57,hw*0.83,hw*0.15,rim_col)
	for i in lugs:
		var angle := TAU*i/lugs + PI/float(lugs)
		_nut(metal,face,_p(rr*0.232,angle,hw*0.815,face),rr*0.051,hw*0.12)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "M91Wheel_%s_%s" % [id,"R" if face<0 else "L"]
	for surface in [tyre,alloy,metal]:
		surface.index()
		surface.commit(mesh)
	for i in 3:
		mesh.surface_set_name(i,["Tyre", "WheelFace", "Mechanical"][i])
	return mesh
