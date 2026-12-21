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

# Irregular, separately drooping lobes leave daylight between sprays; no alpha
# cards. Six asymmetric whorls, 24 sprays x four clockwise faces. One shared
# opaque 96-triangle mesh at all distances, not six stacked cone silhouettes.
static func _crown(material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rings := [6,5,4,4,3,2]
	for band in rings.size():
		var count: int = rings[band]
		var y: float = [0.050,0.184,0.341,0.509,0.658,0.797][band]
		var width: float = [1.0,0.92,0.78,0.63,0.46,0.25][band]
		var turn := 0.34+float(band)*2.39996
		var hub := Vector3(sin(turn)*0.035,minf(1.0,y+0.265),cos(turn)*0.029)
		for n in count:
			var a := turn+TAU*float(n)/float(count)+0.104*sin(band*7.41+n*3.85)
			var radial := Vector3(cos(a),0.0,sin(a))
			var crosswise := Vector3(-radial.z,0.0,radial.x)
			var reach := width*(0.81+0.18*cos(n*4.12+turn))
			var crown_mid := radial*reach*0.51 + Vector3.UP*(y+0.074)
			var left := crown_mid-crosswise*width*0.48+Vector3.UP*0.018
			var right := crown_mid+crosswise*width*0.40-Vector3.UP*0.012
			var keel := radial*reach*0.63+crosswise*0.035+Vector3.UP*(y+0.145)
			var tip := radial*reach + crosswise*width*(0.03+0.135*sin(a*6.0))+Vector3.UP*maxf(0.,y-0.034+0.026*sin(a))
			var dark := Color("354436")
			var leaf := Color("a1ad88").lerp(Color("c6c09b"),0.16+0.14*sin(float(n)*2.01+turn))
			var sun_tip := leaf.lightened(0.09)
			_needles(st,hub,left,keel,dark,leaf.darkened(0.14),leaf)
			_needles(st,keel,left,tip,leaf,leaf.darkened(0.22),sun_tip)
			_needles(st,hub,keel,right,dark,leaf,leaf.darkened(0.22))
			_needles(st,keel,tip,right,leaf,sun_tip,leaf.darkened(0.24))
	var crown := st.commit()
	crown.resource_name = "Android mountain fir / 24 drooping sprays"
	return crown

static func _needles(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,
		ca: Color,cb: Color,cc: Color) -> void:
	var face := (c-a).cross(b-a).normalized()
	if face.y < 0:
		face = -face
		st.set_normal(face)
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cc); st.add_vertex(c)
		st.set_color(cb); st.add_vertex(b)
	else:
		st.set_normal(face)
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cb); st.add_vertex(b)
		st.set_color(cc); st.add_vertex(c)

# Sample the ACTUAL two triangles that cell.landscape() emits, including the
# spur's lateral offset, the changing radius of bends and regional elevation.
static func _on_ground(cell,s: float,side: int,band: int,v: float) -> Vector3:
	var t := floorf(s / 10.0)*10.0
	var u := (s-t)*0.1
	var a: Vector3 = cell.ground(t,side,band)
	var b: Vector3 = cell.ground(t+10.0,side,band)
	var c: Vector3 = cell.ground(t+10.0,side,band+1)
	var d: Vector3 = cell.ground(t,side,band+1)
	return a+(b-a)*(u-v)+(c-a)*v if u>=v else a+(c-a)*u+(d-a)*(v-u)

# An outcrop is tilted along the actual cut, with a broken crown, sloping
# stratum and fractured ends. Each is 18 triangles in the existing terrain
# surface. All points stay beyond the broad off-road/forecourt envelope.
static func _outcrop(cell, s: float, side: int, rng: RandomNumberGenerator, v: float, h: float, length: float, w: float) -> void:
	var axis := A.right(s)*float(side)
	var tangent := (A.point(s+1)-A.point(s-1)).normalized()
	var shape := [
		Vector2(-0.44,0.0),Vector2(-0.35,-0.56),Vector2(0.06,-0.73),
		Vector2(0.48,-0.41),Vector2(0.54,0.32),Vector2(-0.22,0.52)]
	var center := _on_ground(cell,s,side,1,v)
	var foot := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in 6:
		var q: Vector2 = shape[i]
		var along := s+q.x*length
		# Surface sampling for each foot avoids floating at a convex patch.
		var a := _on_ground(cell,along,side,1,clampf(v+q.y*w/26.,0.04,0.97))
		foot.append(a-Vector3.UP*minf(0.65,h*0.18))
		var lift := h*(0.43+0.61*(q.y+0.73)/1.25+0.15*rng.randf())
		rim.append(a-axis*(h*0.13) +tangent*(0.55*q.y)+Vector3.UP*lift)
	var summit := center+axis*(0.10*w)+Vector3.UP*h*1.10
	for i in 6:
		var j := (i+1)%6
		var tone := Color("918b7d").lerp(Color("b1a798"),0.50*rng.randf())
		cell.quad(foot[i],foot[j],rim[j],rim[i],tone,4.0)
		cell.triangle(rim[i],rim[j],summit,tone.lightened(0.095),4.0)

# Add structure to a meadow bank with low, windswept willow clusters:
# miniature opaque leaves, not camera-facing billboards. Their buried roots
# all lie past 30 m and never become invisible driving obstacles.
static func _willow(cell,s: float,side: int,rng: RandomNumberGenerator) -> void:
	var root := _on_ground(cell,s,side,1,rng.randf_range(0.13,0.76))-Vector3.UP*0.09
	var tint := Color("435839").lerp(Color("847544"),rng.randf()*0.53)
	for i in 5:
		var a := rng.randf()*TAU
		var d := Vector3(cos(a),0,sin(a))
		var wing := Vector3(-d.z,0,d.x)
		var width := rng.randf_range(0.48,1.23)
		var h := rng.randf_range(0.65,1.68)
		var stalk := root+d*rng.randf_range(0.23,0.90)
		var peak := stalk+Vector3.UP*h+d*(width*0.42)
		var tip := stalk+d*(width*1.40)+Vector3.UP*h*0.52
		var left := stalk-wing*width*0.56+Vector3.UP*h*0.39
		var right := stalk+wing*width*0.63+Vector3.UP*h*0.34
		cell.triangle(left,tip,peak,tint)
		cell.triangle(peak,tip,right,tint.lightened(0.04))
		cell.triangle(left,peak,stalk,tint.darkened(0.20))
		cell.triangle(stalk,peak,right,tint.darkened(0.12))

static func _dry_work(s: float) -> bool:
	return not A.tunnel(s) and not A.tunnel(s-5.) and not A.bridge(s) and not A.bridge(s-5.) and not A.wet(s)

static func dress_cell(cell, id: int) -> void:
	# Keep the tested count/position of every roadside tree, but vary fullness,
	# lean, foliage hue and silhouette across the woods. No gameplay RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8687+id*1559+A.region_id.unicode_at(0)*481
	for entry in cell.pines:
		var xform: Transform3D = entry[0]
		var wide := rng.randf_range(0.76,1.31)
		var tall := rng.randf_range(0.88,1.15)
		var tilt := rng.randf_range(-0.049,0.049)
		xform.basis = Basis(Vector3.FORWARD,tilt)*xform.basis.scaled_local(Vector3(wide,tall,wide*rng.randf_range(0.88,1.09)))
		entry[0] = xform
		var warm := rng.randf()
		# Instanced foliage tint is multiplied with the per-vertex branch
		# highlights. Never use the prior bright mint/white-shadow palette.
		entry[1] = Color("405440").lerp(Color("7d794a") if A.region_id=="lago_bruma" else Color("6a704c"),warm*warm)
	# Budget independent of old tree count: no more than 76 extra triangles
	# per 50 m, less than the dry wheel-track ribbons already removed in M4.
	for block in 4:
		var t := float(id*A.CELL+block*50)
		var budget := 0
		for j in 10:
			if _dry_work(t+5.*j): budget+=8
		if budget<20: continue
		var side := -1 if rng.randf()<0.5 else 1
		var off := rng.randf_range(9.0,17.0)
		for j in 4:
			var s := t+off+7.4*float(j)
			if s>=t+47.0 or not _dry_work(s): continue
			if A.region_id=="lago_bruma" and absf(s-1250.)<940. and (side<0 or absf(s-1250.)<190.): continue
			var g: Vector3 = cell.ground(s,side,2)
			var lower: Vector3 = cell.ground(s,side,1)
			# First frames: an irregular rock face uphill, shrubs downhill.
			# The far ends are buried in slope, not standalone prop pyramids.
			if g.y-lower.y>4.5 and budget>=18:
				_outcrop(cell,s,side,rng,rng.randf_range(0.31,0.66),rng.randf_range(2.6,6.4),rng.randf_range(8.0,17.0),rng.randf_range(4.0,8.0))
				budget-=18
			elif budget>=20:
				_willow(cell,s,side,rng)
				budget-=20
