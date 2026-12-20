extends RefCounted
## Original Android verge art. All geometry joins the existing opaque cell surface.
## No new nodes, physics, transparency, GPU particles, textures, or idle updates.
const A = preload("res://alps.gd")
const J = preload("res://junction_layout.gd")
const Facilities = preload("res://m11_facilities.gd")

# Call on the main thread before load_at(). Worker jobs receive an immutable bool.
static func attach(stream) -> void:
	stream.mobile_surface_detail = true
	stream.crown = _mountain_spruce(stream.material)
	stream.ground_material.set_shader_parameter("mobile_surface_detail", true)

# Four staggered asymmetric branch fans in the existing pine MultiMesh. Taller
# conical leaders remain legible at phone resolution with 88 faces (120 on PC).
# Instance yaw/height/colour still come from each region's normal generator.
static func _mountain_spruce(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var dark := Color(0.56,0.65,0.57)
	var mid := Color(0.80,0.87,0.76)
	var light := Color(0.98,1.00,0.91)
	for tier in 4:
		var count := 7-tier
		var radius: float = [1.0,0.82,0.56,0.26][tier]
		var base_y: float = [0.02,0.22,0.48,0.71][tier]
		var peak_y: float = [0.40,0.60,0.82,1.00][tier]
		var phase := float(tier)*1.9
		var hub := Vector3(0.046*sin(phase),peak_y,0.038*cos(phase))
		for k in count:
			var a := phase+TAU*k/count
			var radial := Vector3(cos(a),0.0,sin(a))
			var side := Vector3(-radial.z,0.0,radial.x)
			var reach := radius*(0.89+0.11*sin(k*2.67+phase))
			var width := radius*0.46
			var shoulder := radial*reach*0.48 + Vector3.UP*lerpf(base_y,peak_y,0.42)
			var left := shoulder - side*width + Vector3.UP*0.015
			var right := shoulder + side*width - Vector3.UP*0.019
			var ridge := shoulder + radial*reach*0.15 + Vector3.UP*(peak_y-base_y)*0.20
			var tip := radial*reach + side*width*0.11 + Vector3.UP*(base_y+0.021*cos(2.2*k+phase))
			_fan_face(st,hub,left,ridge,dark,mid,light)
			_fan_face(st,left,tip,ridge,mid,light,light)
			_fan_face(st,hub,ridge,right,dark,light,mid)
			_fan_face(st,ridge,tip,right,light,light,mid)
	return st.commit()

static func _fan_face(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	var face := (b-a).cross(c-a).normalized()
	var reverse := face.y > 0.0
	if not reverse: face = -face
	st.set_normal(face)
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cc if reverse else cb); st.add_vertex(c if reverse else b)
	st.set_color(cb if reverse else cc); st.add_vertex(b if reverse else c)

# Per-cell local seeds: do not consume the gameplay/obstacle generator's RNG.
static func decorate(cell, id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 73129 + id*1543 + A.region_id.unicode_at(0)*317
	for j in 10:
		var s := id*A.CELL + 20*j + rng.randf_range(4.0, 15.0)
		var side := -1 if rng.randf() < 0.5 else 1
		if A.tunnel(s) or A.bridge(s) or A.tunnel(s-5.0) or A.bridge(s-5.0):
			continue
		var lateral := rng.randf_range(6.2,11.6)*side
		if A.region_id == "val_sera" and J.blocks(s, lateral, 1.8):
			continue
		if A.region_id != "val_sera" and Facilities.reserved(A.region_id,s,lateral,1.8):
			continue
		if side > 0 and (A.forecourt(s) or (A.spur(s) > 0.0 and absf(lateral-A.spur(s)) < 6.0)):
			continue
		var floor_s := floori(s/10.0)*10
		var u := (s-floor_s)/10.0
		var width := 30.0 + (A.spur(s) if side > 0 else 0.0)
		var v := clampf((absf(lateral)-5.25)/(width-5.25),0.0,1.0)
		var a: Vector3 = cell.ground(floor_s,side,0)
		var b: Vector3 = cell.ground(floor_s+10,side,0)
		var c: Vector3 = cell.ground(floor_s+10,side,1)
		var d: Vector3 = cell.ground(floor_s,side,1)
		# Exact cell triangulation, rather than placing vegetation at road height.
		var anchor := a+(b-a)*(u-v)+(c-a)*v if u>=v else a+(c-a)*u+(d-a)*(v-u)
		var n := ((b-a).cross(c-a) if u>=v else (c-a).cross(d-a)).normalized()
		if n.y < 0: n = -n
		var f := ((b-a)-n*n.dot(b-a)).normalized()
		var r := f.cross(n).normalized()
		var alpine := A.region_id == "col_vetro"
		var leaves := Color("818c58") if alpine else (Color("8d9859") if A.region_id == "val_sera" else Color("729366"))
		var base := anchor - n*0.025
		for k in rng.randi_range(3,7):
			var p := base + r*rng.randf_range(-0.6,0.6)+f*rng.randf_range(-0.9,0.9)
			if rng.randf() < (0.53 if alpine else 0.26):
				_stone(cell,p,r,f,n,rng)
			else:
				_sedge(cell,p,r,f,n,leaves,rng)

static func _sedge(cell, p: Vector3, r: Vector3, f: Vector3, n: Vector3, tint: Color, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(0.28,0.73)
	var start := rng.randf()*TAU
	for k in 5:
		var a := start+k*2.39996
		var stem := r*cos(a) + f*sin(a)
		var across := r*(-sin(a)) + f*cos(a)
		var foot := p + stem*h*0.12
		var bend := foot + n*h*0.62 + stem*h*0.22
		var tip := foot + n*h*rng.randf_range(0.67,1.0) + stem*h*0.72
		var left := foot-across*h*0.11
		var right := foot+across*h*0.11
		# Folded blades: dark contact at the base, silvery seed tips against sun.
		var start_index: int = cell.colors.size()
		cell.triangle(left,right,bend,tint)
		cell.triangle(left,bend,tip,tint)
		cell.colors[start_index] = tint.darkened(0.39)
		cell.colors[start_index+1] = tint.darkened(0.34)
		cell.colors[start_index+3] = tint.darkened(0.39)
		cell.colors[start_index+5] = tint.lerp(Color("d2bd80"),0.44)

static func _stone(cell, p: Vector3, r: Vector3, f: Vector3, n: Vector3, rng: RandomNumberGenerator) -> void:
	var w := rng.randf_range(0.13,0.50)
	var h := w*rng.randf_range(0.28,0.56)
	var yaw := TAU*rng.randf()
	var crest := p+r*w*0.18+f*w*0.14+n*h
	var tint := Color("898982").lerp(Color("b09d80"),rng.randf()*0.50)
	var ring := PackedVector3Array()
	for k in 6:
		var a := yaw+TAU*k/6
		ring.append(p+r*w*cos(a)*rng.randf_range(0.77,1.0)+f*w*sin(a)*0.71)
	for k in 6:
		cell.triangle(ring[k],ring[(k+1)%6],crest,tint.darkened(0.035*float(k%3)))
