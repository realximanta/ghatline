extends RefCounted
## Mobile cut-and-fill landscape. Real asphalt/rock albedos remain local/offline.
## No physics, collision, per-frame compute, transparencies or new draw surface.
const A := preload("res://alps.gd")
const ASPHALT_PATH := "res://visual/m4/asphalt_01.jpg"
const ROCK_PATH := "res://visual/m4/rock_face_03.jpg"
const UV_SCALE := TAU / 12000.0
const ESCARPMENT := [0.,0.,33.,49.,56.,75.,98.,133.,153.]
const VALLEY := [0.,0.,-10.,-29.,-47.,-38.,-9.,34.,84.]

static func attach(stream) -> void:
	stream.mobile_alpine_relief = true
	stream.ground_material.set_shader_parameter("m4_alpine",true)
	stream.ground_material.set_shader_parameter("m4_asphalt",load(ASPHALT_PATH))
	stream.ground_material.set_shader_parameter("m4_rock",load(ROCK_PATH))
	stream.crown = _crown(stream.material)

# Keep forestry anchored through cell.ground() so old scenery doesn't float.
# First 30m (+ the entire gravel fork) are untouched. Rock is cut into the
# valley wall, not placed in the player's legal driving envelope.
static func sculpt(p: Vector3, s: float, side: int, k: int) -> Vector3:
	if k <= 1 or A.region_id != "val_sera":
		return p
	var theta := fposmod(s,A.LENGTH)*UV_SCALE
	var bank := 0.5+0.5*sin(theta*3.0 + 1.12 + 0.27*sin(theta*7.0))
	if side < 0: bank = 1.-bank
	var wall := smoothstep(0.12,0.88,bank)
	var phase := theta*11. + float(side)*0.7
	var buttress := (0.54+0.46*absf(sin(phase*2. + 0.44*sin(theta*6.)))) * (0.83+0.17*cos(theta*43.+float(k)*0.53))
	var peak := lerpf(0.92,1.43,(0.5+0.5*cos(phase))*(0.6+0.4*buttress))
	var cliff: float = ESCARPMENT[k] * (buttress if k<=3 else peak)
	var basin: float = VALLEY[k] * (0.78+0.22*cos(phase+float(k)*0.13))
	# Tunnel entrances retain the tested portal and hill clearance.
	var shelter := 1.0
	for span in [Vector2(1540,1800),Vector2(8440,8760)]:
		var outside := maxf(maxf(span.x-s,s-span.y),0.)
		shelter = minf(shelter,smoothstep(8.,110.,outside))
	# Continuous at the loop seam and at every 200m streaming boundary.
	p.y = lerpf(p.y, A.altitude(s)+lerpf(basin,cliff,wall),shelter)
	return p

# A tightly folded set of opaque bough skirts. Near silhouette is serrated
# without alpha cards/overdraw. 6 x 8 sectors x 2 faces = 96 triangles.
static func _crown(material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var shade := Color("82978b")
	var needles := Color("c5d4b7")
	for band in 6:
		var base := float(band)/7.8
		var wide := 1. - float(band)*0.139
		var phase := float(band)*1.15
		var peak := Vector3(sin(phase)*0.032,minf(1.,base+0.362),cos(phase)*0.021)
		for n in 8:
			var a := phase + TAU*n/8.
			var b := a + TAU/8.
			var mid := (a+b)*0.5
			var l := Vector3(cos(a)*wide*0.57,base+0.071,sin(a)*wide*0.57)
			var r := Vector3(cos(b)*wide*0.57,base+0.071,sin(b)*wide*0.57)
			var jag := 0.9+0.1*sin(n*4.97+phase)
			var tip := Vector3(cos(mid)*wide*jag,maxf(0.,base+0.018*sin(a*3.)),sin(mid)*wide*jag)
			var green := needles.lerp(Color("e5e9c1"),0.2+0.18*cos(float(n)+phase))
			for tri in [[peak,l,tip],[peak,tip,r]]:
				var v0: Vector3 = tri[0]
				var v1: Vector3 = tri[1]
				var v2: Vector3 = tri[2]
				var normal := (v2-v0).cross(v1-v0).normalized()
				if normal.y<0.0: normal = -normal
				st.set_normal(normal)
				st.set_color(shade); st.add_vertex(v0)
				st.set_color(green); st.add_vertex(v1)
				st.set_color(needles); st.add_vertex(v2)
	return st.commit()
