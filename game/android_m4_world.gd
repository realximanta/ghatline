extends RefCounted
## Mobile cut-and-fill landscape. Real asphalt/rock albedos remain local/offline.
## No physics, collision, per-frame compute, alpha blending or new draw surface.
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

# 24 curved, independently drooping sprays. One static 128x64 mipmapped
# foliage texture, one masked material and the same 96-triangle instanced
# mesh; no alpha blending, sorting, additional shadow pass or extra batches.
static var _spray_texture: ImageTexture

static func _spray_stamp() -> ImageTexture:
	if _spray_texture != null:
		return _spray_texture
	var pixels := Image.create_empty(128,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		var v := (float(y)+0.5)/64.0
		for x in 128:
			var u := (float(x)+0.5)/128.0
			var side := absf(v-0.5)*2.0
			# Ripple bands advance across the stem as they move outwards, like
			# needles attached diagonally to many small branches, not noise.
			var raking := u*16.0-side*1.39+0.12*sin(v*15.0)+0.067*sin(u*54.0+v*76.0)
			var ripple := 0.5+0.5*cos(TAU*raking)
			var width := 0.965*sin(PI*pow(u,0.79))
			var spread := width*(0.72+0.28*ripple)
			var coverage := 1.0-smoothstep(spread-0.085,spread+0.045,side)
			# Mostly closed silhouette through the inside of each spray.
			# Small air gaps open at the rim, not across the whole canopy.
			var edge_gaps := smoothstep(0.26,0.68,side/maxf(width,0.05))
			coverage *= 1.0-edge_gaps*(1.0-smoothstep(0.10,0.52,ripple))*0.64
			var fleck := 0.5+0.5*cos(u*193.0-v*87.0)*sin(v*127.0+u*63.0)
			var stem := smoothstep(0.025,0.10,side)
			var grit := clampf(0.16+0.52*ripple+0.25*fleck,0.0,1.0)
			var needle := Color("919975").lerp(Color("e6edc6"),grit)
			needle = Color("80816b").lerp(needle,stem)
			needle.a = coverage
			pixels.set_pixel(x,y,needle)
	pixels.generate_mipmaps()
	_spray_texture = ImageTexture.create_from_image(pixels)
	return _spray_texture

static func _crown(material: Material) -> ArrayMesh:
	# Isolate the pine material from the boxes, fences and collisions using
	# the same source material. Alpha scissor still writes solid depth.
	var pine := material.duplicate() as StandardMaterial3D
	pine.albedo_texture = _spray_stamp()
	pine.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pine.texture_repeat = false
	pine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pine.alpha_scissor_threshold = 0.33
	pine.roughness = 0.96
	pine.metallic_specular = 0.06
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(pine)
	var rings := [5,5,4,4,3,3]
	for band in rings.size():
		var count: int = rings[band]
		var y: float = [0.013,0.161,0.315,0.463,0.627,0.767][band]
		var width: float = [1.00,0.99,0.86,0.70,0.51,0.31][band]
		var turn := 0.34+float(band)*2.39996
		for n in count:
			var a := turn+TAU*float(n)/float(count)+0.17*sin(band*7.41+n*3.85)
			var radial := Vector3(cos(a),0.0,sin(a))
			var crosswise := Vector3(-radial.z,0.0,radial.x)
			var reach := width*(0.77+0.23*cos(n*4.12+turn))
			var drop := 0.035+0.054*sin(float(n)*2.74+turn)
			var branch_width := width*(0.32+0.13*cos(a*3.17))
			var ys := y+0.037*cos(a*3.03+turn)
			var hub := radial*0.055+Vector3.UP*minf(0.99,ys+0.23+0.031*cos(a))
			var mid := radial*reach*0.58+Vector3.UP*(ys+0.049)
			var left := mid-crosswise*branch_width+Vector3.UP*0.005
			var right := mid+crosswise*branch_width*0.83-Vector3.UP*0.014
			var keel := mid+Vector3.UP*0.101+crosswise*0.023*cos(a)
			var tip := radial*reach + crosswise*branch_width*(0.13+0.26*sin(a*8.2))+Vector3.UP*maxf(0.0,ys-drop)
			if band==5 and n==0:
				# Upright uneven leader is a separate spray, not an exposed cone.
				tip = radial*0.084+Vector3.UP
				keel = hub.lerp(tip,0.5)+radial*0.052
				left = keel-crosswise*0.15
				right = keel+crosswise*0.129
				hub = Vector3.UP*0.72
			var leaf := Color("bcc795").lerp(Color("e3dab0"),0.18+0.17*sin(float(n)*2.01+turn))
			var root := _needle_pt(hub,radial*0.31+Vector3.UP,Vector2(0.07,0.5),leaf.darkened(0.42))
			var l := _needle_pt(left,radial*0.24-crosswise*0.66+Vector3.UP*0.54,Vector2(0.53,0.025),leaf.darkened(0.18))
			var k := _needle_pt(keel,radial*0.19+Vector3.UP,Vector2(0.59,0.5),leaf)
			var r := _needle_pt(right,radial*0.23+crosswise*0.61+Vector3.UP*0.57,Vector2(0.57,0.975),leaf.darkened(0.14))
			var t := _needle_pt(tip,radial*0.59+Vector3.UP*0.73,Vector2(0.97,0.5),leaf.lightened(0.06))
			_spray_face(st,root,l,k)
			_spray_face(st,k,l,t)
			_spray_face(st,root,k,r)
			_spray_face(st,k,t,r)
	var crown := st.commit()
	crown.resource_name = "Android fir / smooth 24 needle sprays"
	return crown

static func _needle_pt(p: Vector3, n: Vector3, uv: Vector2, color: Color) -> Array:
	return [p,n.normalized(),uv,color]

static func _spray_face(st: SurfaceTool,a: Array,b: Array,c: Array) -> void:
	var ab: Vector3 = b[0]-a[0]
	var ac: Vector3 = c[0]-a[0]
	var shading: Vector3 = a[1]+b[1]+c[1]
	var reverse := ac.cross(ab).dot(shading)<0.0
	for vertex in ([a,c,b] if reverse else [a,b,c]):
		st.set_normal(vertex[1])
		st.set_uv(vertex[2])
		st.set_color(vertex[3])
		st.add_vertex(vertex[0])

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
