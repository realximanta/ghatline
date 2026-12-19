extends RefCounted
## Original fictional light and touring hatchbacks. Measurements are metres in
## the M9 body mount's canonical frame: rear axle at zero, nose toward -Z.
## Meshes only: no collisions, lights, controls, updates or skeletons.
const Finish = preload("res://m91_vehicle_finish.gd")
const PIVOT := Vector3(0.78, 0.0, -1.98)
const PANE := Vector3(-0.025, 1.13, 0.65)
const DOOR_START := -1.98
const DOOR_END := -0.68
static var _cache := {}

class Press:
	var id: String
	var offset := Vector3.ZERO
	var brushes := {}
	func _init(which: String, origin := Vector3.ZERO) -> void:
		id = which
		offset = origin
	func brush(role: String) -> SurfaceTool:
		if not brushes.has(role):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(Finish.mat(StringName(role),id))
			brushes[role] = st
		return brushes[role]
	func tri(role: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
		var cross := (b-a).cross(c-a)
		if cross.length_squared() < 1e-15:
			return
		var st := brush(role)
		# Godot front faces use clockwise winding.
		st.add_vertex(a-offset)
		if cross.dot(out) > 0.0:
			st.add_vertex(c-offset)
			st.add_vertex(b-offset)
		else:
			st.add_vertex(b-offset)
			st.add_vertex(c-offset)
	func quad(role: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,out: Vector3) -> void:
		tri(role,a,b,c,out)
		tri(role,a,c,d,out)
	func bake() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for role in brushes:
			var st: SurfaceTool = brushes[role]
			st.generate_normals()
			st.index()
			st.commit(mesh)
			mesh.surface_set_name(mesh.get_surface_count()-1,role)
		return mesh

static func _mesh_node(parent: Node3D, title: String, mesh: ArrayMesh, shadow: bool) -> void:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	if not shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

static func build(vehicle_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "HatchCoachwork"
	if vehicle_id not in ["kaveri", "konkan"]:
		return root
	_make(vehicle_id)
	_mesh_node(root,"PressedBody",_cache[vehicle_id][0],true)
	_mesh_node(root,"FixedGlazing",_cache[vehicle_id][1],false)
	return root

## Attach under the real swinging door, not under body. The right-hand door
## skin and handle follow that pivot; the front passenger door remains fixed.
static func build_door(vehicle_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "HatchDoorPressing"
	if vehicle_id in ["kaveri","konkan"]:
		_make(vehicle_id)
		_mesh_node(root,"DoorShell",_cache[vehicle_id][2],true)
	return root

## Assign to existing animated driver window. Its origin and lowering travel
## are unchanged. The open door / open pane do not leave a fixed duplicate.
static func window_mesh(vehicle_id: String) -> ArrayMesh:
	if vehicle_id not in ["kaveri","konkan"]:
		return null
	_make(vehicle_id)
	return _cache[vehicle_id][3]

static func _make(id: String) -> void:
	if _cache.has(id):
		return
	var shell := Press.new(id)
	var glass := Press.new(id)
	var door := Press.new(id,PIVOT)
	var moving_glass := Press.new(id,PIVOT+PANE)
	var sport := id == "konkan"
	_lower(shell,door,sport)
	_canopy(shell,door,glass,moving_glass,sport)
	_details(shell,door,sport)
	_cache[id] = [shell.bake(),glass.bake(),door.bake(),moving_glass.bake()]

# A crowned hood, strongly raked glass and tapered hips distinguish the
# touring hatch. The city hatch gets a short snub nose and tall, upright tail.
static func _nose(s: bool) -> float:
	return -2.846 if s else -2.889
static func _tail(s: bool) -> float:
	return 0.8375 if s else 0.8825
static func _cowl(s: bool) -> float:
	return -2.11 if s else -2.045
static func _backfoot(s: bool) -> float:
	return 0.735 if s else 0.78
static func _roofnose(s: bool) -> float:
	return -1.44 if s else -1.585
static func _roofback(s: bool) -> float:
	return 0.13 if s else 0.335

static func _width(s: bool,z: float) -> float:
	var front := 1.0-smoothstep(_nose(s),-2.46,z)
	var rear := smoothstep(0.37,_tail(s),z)
	return 0.825 - front*(0.15 if s else 0.125) - rear*(0.135 if s else 0.12)

static func _belt(s: bool,z: float) -> float:
	var hood := smoothstep(_nose(s),_cowl(s),z)
	return (0.735 if s else 0.748) + (0.158 if s else 0.142)*hood + (0.067 if s else 0.031)*smoothstep(-0.72,0.64,z)

static func _bottom(z: float) -> float:
	const R := 0.358
	var d := minf(absf(z),absf(z+2.4))
	if d < R:
		return 0.32 + sqrt(maxf(0.0,R*R-d*d))
	return lerpf(0.32,0.248,smoothstep(R,R+0.062,d))

# Cross-section along each stamped fender: rolled lip, convex sidewall,
# shoulder crease, and a narrower glazing line. Local outward normals are
# smoothed by SurfaceTool across each shared station and ring.
static func _side(s: bool,sign_x: int,z: float,t: float) -> Vector3:
	var w := _width(s,z)
	var waist := 0.035 if s else 0.040
	var inset := (1.0-t)*(1.0-t)*waist + t*t*t*0.032
	return Vector3(sign_x*(w-inset),lerpf(_bottom(z),_belt(s,z),t),z)

static func _stations(s: bool) -> Array[float]:
	var zs: Array[float] = [_nose(s),_nose(s)+0.06,_nose(s)+0.14,DOOR_START,_cowl(s),
		-1.78,-1.54,-1.31,-1.07,-0.86,DOOR_END,-0.49,0.48,0.57,0.68,_backfoot(s),_tail(s)]
	for centre in [-2.4,0.0]:
		for j in range(17):
			var z := float(centre)-0.358*cos(PI*float(j)/16.0)
			zs.append(z)
		zs.append(float(centre)-0.42)
		zs.append(float(centre)+0.42)
	zs.sort()
	return zs

static func _lower(shell: Press,door: Press,s: bool) -> void:
	var zs := _stations(s)
	var rows := [0.0,0.11,0.31,0.65,0.78,0.94,1.0]
	for sign_x in [-1,1]:
		var vector := Vector3(float(sign_x),0,0)
		for j in range(zs.size()-1):
			var a := zs[j]
			var b := zs[j+1]
			if absf(a-b) < 0.00001:
				continue
			var moving: bool = sign_x == 1 and (a+b)*0.5 > DOOR_START and (a+b)*0.5 < DOOR_END
			var p: Press = door if moving else shell
			for k in range(rows.size()-1):
				var role := "trim" if k == 0 and _bottom((a+b)*0.5) < 0.315 else "paint"
				p.quad(role,_side(s,sign_x,a,rows[k]),_side(s,sign_x,b,rows[k]),_side(s,sign_x,b,rows[k+1]),_side(s,sign_x,a,rows[k+1]),vector)
			# Close the rolled fender return but leave the wheels unobstructed.
			var e := _side(s,sign_x,a,0)
			var f := _side(s,sign_x,b,0)
			p.quad("trim",e,f,f-vector*0.065,e-vector*0.065,Vector3.DOWN)
			# Bonnet and short boot deck are domed; the centre of the cabin
			# is *not* covered by a solid cap at beltline.
			if b <= _cowl(s)+0.00001 or a >= _backfoot(s)-0.00001:
				for k in range(8):
					var t0 := float(k)/8.0
					var t1 := float(k+1)/8.0
					shell.quad("paint",_deck(s,a,t0,sign_x),_deck(s,b,t0,sign_x),_deck(s,b,t1,sign_x),_deck(s,a,t1,sign_x),Vector3.UP)
		# Fitted inner skins give the open door thickness, without plugging
		# its doorway. Root updates the moving pane, not an extra animation.
		for z in [DOOR_START,DOOR_END]:
			var a := _side(s,sign_x,z,0)
			var b := _side(s,sign_x,z,1)
			var p: Press = door if sign_x == 1 else shell
			p.quad("trim",a,b,b-vector*0.055,a-vector*0.055,Vector3.FORWARD if z==DOOR_START else Vector3.BACK)
		var skin: Press = door if sign_x == 1 else shell
		for k in range(rows.size()-1):
			var r0: float = rows[k]
			var r1: float = rows[k+1]
			var off := vector*0.055
			skin.quad("trim",_side(s,sign_x,DOOR_START,r0)-off,_side(s,sign_x,DOOR_END,r0)-off,_side(s,sign_x,DOOR_END,r1)-off,_side(s,sign_x,DOOR_START,r1)-off,-vector)
		# Inner sill lies below the doorway, for a real opening when P or
		# the driver's clickable switch opens the door.
		_box(shell,"trim",Vector3(sign_x*0.738,0.253,-1.33),Vector3(0.089,0.035,1.36))
	for rear in [false,true]:
		var z := _tail(s) if rear else _nose(s)
		var direction := Vector3.BACK if rear else Vector3.FORWARD
		for sign_x in [-1,1]:
			for k in range(8):
				var t0 := float(k)/8.0
				var t1 := float(k+1)/8.0
				var a := _deck(s,z,t0,sign_x)
				var b := _deck(s,z,t1,sign_x)
				# Sculpt the bumper face inwards at the corners to leave the
				# original, live lamp positions unobscured.
				for j in range(4):
					var h0 := float(j)/4.0
					var h1 := float(j+1)/4.0
					shell.quad("trim" if j==0 else "paint",_end(a,t0,h0,direction),_end(b,t1,h0,direction),_end(b,t1,h1,direction),_end(a,t0,h1,direction),direction)
	# Shallow wheelhouse coverage, not the original full-width boxes through
	# both axles. Chassis seams only, no collisions or physics are changed.
	_box(shell,"trim",Vector3(0,0.267,-1.07),Vector3(1.30,0.060,3.52))

static func _deck(s: bool,z: float,t: float,sign_x: int) -> Vector3:
	var p := _side(s,sign_x,z,1)
	p.x *= t
	p.y += 0.043*(1.0-t*t)
	return p

static func _end(top: Vector3,t: float,h: float,dir: Vector3) -> Vector3:
	var p := top
	p.y = lerpf(0.299 + 0.015*t,top.y,h)
	# Roll the corners rearward *below* the hood seam.
	p.z -= dir.z*(1.0-h)*(0.01+0.105*t*t)
	if dir.z < 0.0:
		# Recess the band behind the actual headlight units rather than burying
		# the inner edge of a functioning dipped lamp below the nose skin.
		p.z += 0.038*sin(PI*h)*smoothstep(0.24,0.48,t)
	p.x *= 0.97 + 0.03*h
	return p

# Parametric greenhouse: sills stay wide, the A and C pillars converge in
# both plan and elevation. Windscreens and roof share exact edge vertices.
static func _cab(s: bool, side: int,u: float,h: float) -> Vector3:
	var zb := lerpf(_cowl(s),_backfoot(s),u)
	var zt := lerpf(_roofnose(s),_roofback(s),u)
	var w0 := absf(_side(s,1,zb,1).x)
	var w1 := (0.66 if s else 0.689)-0.034*pow(absf(2.0*u-1.0),2)
	var y0 := _belt(s,zb)
	var y1 := (1.455 if s else 1.473) + 0.018*sin(PI*u)
	return Vector3(side*(lerpf(w0,w1,h) + 0.014*sin(PI*h)),lerpf(y0,y1,h),lerpf(zb,zt,h))

static func _roof(s: bool,u: float,l: float) -> Vector3:
	var p := _cab(s,1,u,1)
	p.x *= l
	p.y += (0.065 if s else 0.048)*(1.0-l*l)
	return p

static func _wind(s: bool,rear: bool,l: float,h: float) -> Vector3:
	var u := 1.0 if rear else 0.0
	var p := _cab(s,1,u,h)
	p.x *= l
	p.y += (1.0-l*l)*lerpf(0.043,0.065 if s else 0.048,h)
	p.z += (1.0-l*l)*sin(PI*h)*(0.022 if rear else -0.028)
	return p

# Pane surface stays in a separate no-shadow mesh. The right front pane can
# slide down into the door, independently of the upper frame.
static func _canopy(shell: Press,door: Press,fixed: Press,moving: Press,s: bool) -> void:
	for j in range(8):
		var u0 := float(j)/8.0
		var u1 := float(j+1)/8.0
		for k in range(12):
			var l0 := -1.0+float(k)/6.0
			var l1 := -1.0+float(k+1)/6.0
			shell.quad("roof" if s else "paint",_roof(s,u0,l0),_roof(s,u1,l0),_roof(s,u1,l1),_roof(s,u0,l1),Vector3.UP)
	for rear in [false,true]:
		var us := [-1.0,-0.92,-0.86,-0.52,0.0,0.52,0.86,0.92,1.0]
		var hs := [0.0,0.048,0.11,0.42,0.73,0.90,0.95,1.0]
		var dir := (Vector3.BACK if rear else Vector3.FORWARD)+Vector3.UP*0.35
		for j in range(us.size()-1):
			for k in range(hs.size()-1):
				var x: float = (us[j]+us[j+1])*0.5
				var h: float = (hs[k]+hs[k+1])*0.5
				var role := "glass_rear" if rear else "glass"
				if absf(x)>0.92 or h>0.95:
					role="paint"
				elif absf(x)>0.86 or h<0.11 or h>0.90:
					role="trim"
				var part: Press = fixed if role.begins_with("glass") else shell
				part.quad(role,_wind(s,rear,us[j],hs[k]),_wind(s,rear,us[j+1],hs[k]),_wind(s,rear,us[j+1],hs[k+1]),_wind(s,rear,us[j],hs[k+1]),dir)
	for sign_x in [-1,1]:
		var dir := Vector3(sign_x,0.1,0)
		var b := inverse_lerp(_cowl(s),_backfoot(s),DOOR_END)
		var a := inverse_lerp(_cowl(s),_backfoot(s),DOOR_START)
		var quarter := 0.82 if s else 0.835
		# Vary the sail panel by model: Konkan rises to a shallow quarter
		# glass; the city hatch's larger daylight opening is more upright.
		var us := [0.0,a,a+0.021,0.20,0.34,b-0.022,b,b+0.026,0.64,quarter,quarter+0.024,0.94,1.0]
		var hs := [0.0,0.045,0.102,0.36,0.66,0.91,0.965,1.0]
		for j in range(us.size()-1):
			var u: float = (us[j]+us[j+1])*0.5
			for k in range(hs.size()-1):
				var h: float = (hs[k]+hs[k+1])*0.5
				var front: bool = u > a and u < b
				var pane: bool = ((u>a+0.021 and u<b-0.022) or (u>b+0.026 and u<quarter)) and h>=0.102 and h<0.91
				var role := "glass" if front else "glass_rear"
				if not pane:
					role = "trim" if (u <= b+0.026 and u >= b-0.022) or (h<0.102 and h>=0.045) or (h>=0.91 and h<0.965) or (u>=quarter and u<quarter+0.024) else "paint"
				var part: Press = (moving if pane else door) if sign_x==1 and front else (fixed if pane else shell)
				part.quad(role,_side_cab(s,sign_x,us[j],hs[k],quarter),_side_cab(s,sign_x,us[j+1],hs[k],quarter),_side_cab(s,sign_x,us[j+1],hs[k+1],quarter),_side_cab(s,sign_x,us[j],hs[k+1],quarter),dir)

static func _side_cab(s: bool,side: int,u: float,h: float,q: float) -> Vector3:
	var p := _cab(s,side,u,h)
	# Quarter-window rear edge slopes forward near its tip; the outer
	# greenhouse boundary remains exactly welded to the boot and roof.
	var influence := maxf(0.0,1.0-absf(u-q)/0.17)
	p.z -= (0.22 if s else 0.09)*influence*sin(PI*h*0.77)*minf(1.0,(1.0-h)*8.0)
	return p

static func _details(shell: Press,door: Press,s: bool) -> void:
	for side in [-1,1]:
		var part: Press = door if side==1 else shell
		_mirror(part,side,s)
		# Low inset pull handle and a tiny returning standoff at either end.
		var a := _side(s,side,-0.95,0.835)
		var b := _side(s,side,-0.783,0.845)
		var n := Vector3(side,0,0)
		_box(part,"trim",0.5*(a+b)+n*0.008,Vector3(0.022,0.047,0.196))
		_bar(part,"brushed",a+n*0.021,b+n*0.021,0.011,0.011)
		# A narrow coach line follows the flank, not a texture pasted on a box.
		for i in range(12):
			var a_z := lerpf(DOOR_START,DOOR_END,float(i)/12.0)
			var b_z := lerpf(DOOR_START,DOOR_END,float(i+1)/12.0)
			var v := _side(s,side,a_z,0.708)+n*0.002
			var w := _side(s,side,b_z,0.708)+n*0.002
			part.quad("accent" if s else "trim",v,w,w+Vector3.UP*0.008,v+Vector3.UP*0.008,n)
	# Bespoke nose grille with a deep visual recess, not a giant air intake.
	var face := _nose(s)-0.004
	var span := 0.48 if s else 0.42
	var h := 0.10 if s else 0.075
	_box(shell,"grille",Vector3(0,0.51,face),Vector3(span*2.0,h*2.0,0.018))
	for i in range(3):
		var y := 0.51-h*0.55 + i*h*0.53
		var stretch := 0.81 if i==0 else (0.94 if i==1 else 0.88)
		_bar(shell,"brushed" if i==2 else "trim",Vector3(-span*stretch,y,face-0.011),Vector3(span*stretch,y,face-0.011),0.006,0.006)
	# Recess behind existing live brake / indicator lamps. Face details
	# stay behind lamp front faces and do not simulate independent lights.
	var rear := _tail(s)
	_box(shell,"trim",Vector3(0,0.55,rear-0.001),Vector3(0.55,0.151,0.014))
	_box(shell,"brushed",Vector3(0,0.553,rear+0.0045),Vector3(0.48,0.112,0.006))
	_bar(shell,"trim",Vector3(-0.305,0.934,_backfoot(s)+0.004),Vector3(0.19,0.972,_backfoot(s)+0.004),0.011,0.009)

# Original two-piece mirror pod. The silver face looks rearward, the black
# bezel seats in the small painted convex shell. No extra mirror camera.
static func _mirror(p: Press,side: int,s: bool) -> void:
	var root := Vector3(side*0.765,0.978,-1.824)
	var joint := Vector3(side*0.882,1.031,-1.79)
	_bar(p,"trim",root,joint,0.027,0.022)
	var c := Vector3(side*0.927,1.056,-1.775)
	var center := c
	center.y -= 0.003
	center.z -= 0.096
	var contour: Array[Vector3] = []
	for i in range(16):
		var a := TAU*float(i)/16.0
		var x := cos(a)
		var y := sin(a)
		contour.append(Vector3(side*x*(0.115 if s else 0.109), y*(0.052 if s else 0.057)+0.009*x,0.014*x))
	for i in range(16):
		var v := contour[i]
		var w := contour[(i+1)%16]
		var outer := (v+w)*0.5
		var a := c + v
		var b := c + w
		var front_a := c+v*0.79 + Vector3.FORWARD*0.067
		var front_b := c+w*0.79 + Vector3.FORWARD*0.067
		var rear_a := c+v*0.93 + Vector3.BACK*0.015
		var rear_b := c+w*0.93 + Vector3.BACK*0.015
		p.tri("paint",center,front_a,front_b,Vector3.FORWARD)
		p.quad("paint",front_a,front_b,b,a,outer+Vector3.FORWARD*0.021)
		p.quad("trim",a,b,rear_b,rear_a,outer+Vector3.BACK*0.018)
		p.tri("brushed",rear_a,rear_b,c+Vector3.BACK*0.022,Vector3.BACK)

static func _bar(p: Press,role: String,a: Vector3,b: Vector3,width: float,height: float) -> void:
	var d := (b-a).normalized()
	var side := d.cross(Vector3.UP).normalized()*width
	var up := side.normalized().cross(d)*height
	var pts := [a-side-up,a+side-up,a+side+up,a-side+up,b-side-up,b+side-up,b+side+up,b-side+up]
	_hexa(p,role,pts)
static func _box(p: Press,role: String,c: Vector3,dim: Vector3) -> void:
	var r := dim*0.5
	_hexa(p,role,[c+Vector3(-r.x,-r.y,-r.z),c+Vector3(r.x,-r.y,-r.z),c+Vector3(r.x,r.y,-r.z),c+Vector3(-r.x,r.y,-r.z),c+Vector3(-r.x,-r.y,r.z),c+Vector3(r.x,-r.y,r.z),c+r,c+Vector3(-r.x,r.y,r.z)])
static func _hexa(p: Press,role: String,v: Array) -> void:
	var center: Vector3=(v[0]+v[6])*0.5
	for q in [[0,1,2,3],[4,5,6,7],[0,4,7,3],[1,5,6,2],[0,1,5,4],[3,2,6,7]]:
		var n: Vector3=(v[q[0]]+v[q[2]])*0.5-center
		p.quad(role,v[q[0]],v[q[1]],v[q[2]],v[q[3]],n)
