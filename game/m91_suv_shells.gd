extends RefCounted
## Original Nilgiri / Satpura panel lofts. Coordinates are metres in the
## unscaled Kaveri body frame: +X driver's side, -Z nose, rear axle at Z 0.
## Three cached meshes share immutable resources. The door/window vertices
## use the same body-space origin as the fixed shell: mount them on the
## preserved moving nodes with their *closed* inverse local translations.
const Finish := preload("res://m91_vehicle_finish.gd")
const BODY := "FixedShell"
const DOOR := "DoorSkin"
const WINDOW := "DoorPane"
const HINGE_Z := -1.98
const LATCH_Z := -0.67
static var _meshes: Dictionary = {}

class Panels:
	var groups: Dictionary = {}
	func tri(role: String, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
		var cross := (b-a).cross(c-a)
		if cross.length_squared() < 1e-12:
			return
		var reverse := cross.dot(outward) > 0.0
		var n := cross.normalized() * (1.0 if reverse else -1.0)
		if not groups.has(role):
			var builder := SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[role] = builder
		var st: SurfaceTool = groups[role]
		for p: Vector3 in [a,c,b] if reverse else [a,b,c]:
			st.set_normal(n)
			st.add_vertex(p)
	func quad(role: String, a: Vector3,b: Vector3,c: Vector3,d: Vector3,outward: Vector3) -> void:
		tri(role,a,b,c,outward)
		tri(role,a,c,d,outward)
	func strip(role: String, first: Array, second: Array, outward: Vector3) -> void:
		for i in first.size()-1:
			quad(role,first[i],first[i+1],second[i+1],second[i],outward)
	# A tapered blade with a rectangular section. Corners look crisp without
	# paying for a separate node, primitive or material override per piece.
	func blade(role: String,a: Vector3,b: Vector3,width: float,height: float,guide: Vector3) -> void:
		var axis := (b-a).normalized()
		var u := axis.cross(guide).normalized() * width * 0.5
		var v := u.normalized().cross(axis) * height * 0.5
		var ends: Array = []
		for p: Vector3 in [a,b]:
			ends.append([p+u+v,p-u+v,p-u-v,p+u-v])
		for i in 4:
			var j := (i+1)%4
			quad(role,ends[0][i],ends[0][j],ends[1][j],ends[1][i],(ends[0][i]+ends[0][j])*0.5-a)
		quad(role,ends[0][0],ends[0][1],ends[0][2],ends[0][3],-axis)
		quad(role,ends[1][0],ends[1][1],ends[1][2],ends[1][3],axis)
	func mesh(id: String) -> ArrayMesh:
		var mesh_out := ArrayMesh.new()
		for role: String in groups:
			var st: SurfaceTool = groups[role]
			st.set_material(Finish.mat(StringName(role),id))
			st.index()
			st.commit(mesh_out)
			mesh_out.surface_set_name(mesh_out.get_surface_count()-1,role)
		return mesh_out

static func build(vehicle_id: String) -> Node3D:
	var vehicle := Node3D.new()
	vehicle.name = "M91SUVShell"
	if vehicle_id not in ["nilgiri","satpura"]:
		return vehicle
	if not _meshes.has(vehicle_id):
		var fixed := Panels.new()
		var door := Panels.new()
		var pane := Panels.new()
		var rugged := vehicle_id == "satpura"
		_lower(fixed,door,rugged)
		_greenhouse(fixed,door,pane,rugged)
		_ends(fixed,rugged)
		_details(fixed,door,rugged)
		_meshes[vehicle_id] = [fixed.mesh(vehicle_id),door.mesh(vehicle_id),pane.mesh(vehicle_id)]
	var names := [BODY,DOOR,WINDOW]
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[vehicle_id][i]
		mi.name = names[i]
		if i==2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vehicle.add_child(mi)
	return vehicle

# Actual notch in the side panels above all four tyres, not painted arches.
# Elliptical union follows both solver axle centers, with clearance at bump.
static func _edge_y(z: float,rugged: bool) -> float:
	var sill := 0.315 if rugged else 0.265
	var clearance := 0.447 if rugged else 0.411
	for axle: float in [-2.4,0.0]:
		var dz := absf(z-axle)
		if dz < clearance:
			return maxf(sill,0.317 + clearance*sqrt(maxf(0.0,1.0-pow(dz/clearance,2.0))))
	return sill

static func _width(z: float,r: bool) -> float:
	var taper := smoothstep(2.51,2.86,-z)*float(0.065 if r else 0.135)
	taper += smoothstep(0.55,0.86,z)*float(0.050 if r else 0.119)
	return 0.821-taper

static func _belt(z: float,r: bool) -> float:
	return 0.930 - 0.056*smoothstep(2.08,2.86,-z) if r else 0.908 + 0.023*smoothstep(-1.25,0.53,z) - 0.109*smoothstep(1.98,2.86,-z) - 0.033*smoothstep(0.40,0.84,z)

static func _section(z: float,s: float,r: bool) -> Array:
	var w := _width(z,r)
	var low := _edge_y(z,r)
	var belt := _belt(z,r)
	# Rolled shoulder, inset character line and a returned arch lip. Each
	# longitudinal station has its own floor so no rectangular tyre masking.
	return [
		Vector3(s*(w-0.097),low+0.002,z), Vector3(s*(w-0.017),low,z),
		Vector3(s*w,low+0.029,z),Vector3(s*(w-0.008),lerpf(low+0.03,belt,0.56),z),
		Vector3(s*(w-0.002),lerpf(low+0.03,belt,0.81),z),
		Vector3(s*(w-0.004),belt-0.042,z),Vector3(s*(w-0.030),belt-0.006,z),
		Vector3(s*(w-0.058),belt+0.005,z)
	]

static func _lower(f: Panels,door: Panels,r: bool) -> void:
	var stations: Array[float] = [-2.845,-2.79,-2.65,HINGE_Z,LATCH_Z,0.58,0.72,0.84]
	var clearance := 0.447 if r else 0.411
	for axle: float in [-2.4,0.0]:
		for i in 19:
			var z := axle - clearance*cos(PI*float(i)/18.0)
			if z > -2.845 and z < 0.84:
				stations.append(z)
	stations.sort()
	for s: float in [-1.0,1.0]:
		for i in stations.size()-1:
			var z1 := stations[i]
			var z2 := stations[i+1]
			var is_door := (z1+z2)*0.5>HINGE_Z and (z1+z2)*0.5<LATCH_Z
			var target := door if is_door and s>0.0 else f
			# Leave a real, narrow shut-line instead of a full-depth decal.
			if is_door and is_equal_approx(z1,HINGE_Z): z1 += 0.005
			if is_door and is_equal_approx(z2,LATCH_Z): z2 -= 0.005
			var a := _section(z1,s,r)
			var b := _section(z2,s,r)
			for j in a.size()-1:
				var name := "trim" if j<=1 else "paint"
				# Molded outer lip: an exposed fender rather than a black
				# semicircle painted on an otherwise solid block.
				if j==2 and maxf(a[1].y,b[1].y)>0.36:
					var a3: Vector3 = a[2].lerp(a[3],0.16 if r else 0.08)
					var b3: Vector3 = b[2].lerp(b[3],0.16 if r else 0.08)
					target.quad("trim",a[2],a3,b3,b[2],Vector3(s,0,0))
					target.quad("paint",a3,a[3],b[3],b3,Vector3(s,0,0))
					continue
				target.quad(name,a[j],a[j+1],b[j+1],b[j],Vector3(s,-0.3 if j<=1 else 0.0,0))
			# Door has an inside face and edge returns; no fixed panel covers
			# its opening. This also stops a lowered pane showing outside.
			if is_door:
				var i1 := Vector3(s*0.708,a[1].y+0.025,z1)
				var i2 := Vector3(s*0.708,b[1].y+0.025,z2)
				var u1 := Vector3(s*0.718,a[7].y,z1)
				var u2 := Vector3(s*0.718,b[7].y,z2)
				target.quad("trim",i1,u1,u2,i2,Vector3(-s,0,0))
				target.quad("trim",a[7],u1,u2,b[7],Vector3.UP)
				if is_equal_approx(stations[i],HINGE_Z):
					target.quad("trim",a[1],a[7],u1,i1,Vector3.FORWARD)
				if is_equal_approx(stations[i+1],LATCH_Z):
					target.quad("trim",b[1],b[7],u2,i2,Vector3.BACK)

# A crown loft joining sampled transverse sections. Unlike a scaled box,
# both the station width and lateral roll vary along the roof/bonnet.
static func _crown(f: Panels,role: String,sections: Array,roll: float) -> void:
	var old: Array = []
	for q: Vector3 in sections: # z, edge height, half-width
		var section: Array = []
		for x: float in [-1.0,-0.94,-0.78,-0.48,0.0,0.48,0.78,0.94,1.0]:
			section.append(Vector3(q.z*x,q.y+roll*(1.0-x*x),q.x))
		if not old.is_empty(): f.strip(role,old,section,Vector3.UP)
		old = section

static func _greenhouse(f: Panels,door: Panels,pane: Panels,r: bool) -> void:
	var af := -1.80 if r else -1.60
	var top_back := 0.495 if r else 0.255
	var bottom_back := 0.72
	var width_top := 0.704 if r else 0.670
	var glass_bottom := 0.947 if r else 0.935
	var top := 1.449 if r else 1.434
	var edge := 0.755
	var roof_edge := width_top+0.018
	_crown(f,"roof",[
		Vector3(af-0.040,top+0.001,roof_edge-0.020),Vector3(af+0.050,top+0.021,roof_edge),
		Vector3(-0.72,top+0.029,roof_edge+0.007),Vector3(top_back-0.09,top+0.013,roof_edge),
		Vector3(top_back+0.018,top-0.009,roof_edge-0.015)],0.043 if r else 0.056)
	# Gently bowed front and rear windows, single-sided geometry with a
	# two-sided, low-opacity material. Cut the roof clear of cockpit camera.
	_glazed_end(f,r, -1.984,af, glass_bottom,top,edge,width_top, false)
	_glazed_end(f,r, bottom_back,top_back,glass_bottom+0.007,top-0.010,edge,width_top, true)
	for s: float in [-1.0,1.0]:
		var axis := Vector3(s,0,0)
		var a_base := Vector3(s*edge,glass_bottom,HINGE_Z)
		var a_top := Vector3(s*width_top,top,af)
		var b_base := Vector3(s*edge,glass_bottom+0.005,LATCH_Z)
		var b_top := Vector3(s*width_top,top+0.016,LATCH_Z)
		var d_base := Vector3(s*(edge-0.022),glass_bottom+0.012,bottom_back)
		var d_top := Vector3(s*(width_top-0.012),top-0.010,top_back)
		var c_base := Vector3(s*edge,glass_bottom+0.012,0.14)
		var c_top := Vector3(s*width_top,top+0.005,0.105 if r else 0.025)
		var target := door if s>0 else f
		var glazing := pane if s>0 else f
		glazing.quad("glass",a_base,a_top,b_top,b_base,axis)
		f.quad("glass_rear",b_base,b_top,c_top,c_base,axis)
		f.quad("glass_rear",c_base,c_top,d_top,d_base,axis)
		# Narrow body-coloured A/D pillars over real glass disks. A deliberately
		# wider C blade on the crossover terminates its upswept quarterlight.
		f.blade("paint",a_base,a_top,0.050,0.037,axis)
		f.blade("trim",b_base,b_top,0.061,0.034,axis)
		f.blade("trim",c_base,c_top,0.033,0.034,axis)
		f.blade("paint",d_base,d_top,0.074 if r else 0.106,0.053,axis)
		target.blade("trim",a_base+Vector3.UP*0.003,b_base+Vector3.UP*0.003,0.029,0.031,axis)
		f.blade("trim",b_base,d_base,0.028,0.031,axis)
		f.blade("trim",a_top,b_top,0.038,0.032,axis)
		f.blade("trim",b_top,d_top,0.039,0.032,axis)
		for span in [[a_base,b_base],[b_base,c_base],[c_base,d_base]]:
			var from: Vector3 = span[0]
			var to: Vector3 = span[1]
			var owner := target if from==a_base else f
			var foot0: Vector3 = _section(from.z,s,r)[7]
			var foot1: Vector3 = _section(to.z,s,r)[7]
			owner.quad("paint",foot0,foot1,to,from,Vector3(s,0.75,0))
		# No side glass fixed in the moving driver aperture.
		target.blade("alloy",Vector3(s*0.807,0.831,-0.998),Vector3(s*0.810,0.837,-0.835),0.024,0.020,axis)
		f.blade("trim",Vector3(s*0.808,0.836,0.145),Vector3(s*0.810,0.843,0.284),0.023,0.019,axis)

static func _glazed_end(f: Panels,r: bool,bz: float,tz: float,by: float,ty: float,bw: float,tw: float,rear: bool) -> void:
	var side := 1.0 if rear else -1.0
	var upper: Array = []
	var lower: Array = []
	for x: float in [-1.0,-0.78,-0.42,0.0,0.42,0.78,1.0]:
		var arc := 1.0-x*x
		upper.append(Vector3(x*tw,ty+0.026*arc,tz+side*0.032*arc))
		lower.append(Vector3(x*bw,by-0.014*arc,bz+side*0.041*arc))
	f.strip("glass_rear" if rear else "glass",upper,lower,Vector3(0,0.25,side))
	var top_edge := []
	var lower_edge := []
	for i in upper.size():
		top_edge.append(upper[i]+Vector3(0,0.016,-side*0.012))
		lower_edge.append(lower[i]+Vector3(0,-0.021,side*0.009))
	f.strip("trim",upper,top_edge,Vector3(0,0.3,side))
	f.strip("trim",lower,lower_edge,Vector3(0,0.3,side))
	if not rear:
		var foot: Array = []
		for x: float in [-1.0,-0.78,-0.42,0.0,0.42,0.78,1.0]:
			var arc := 1.0-x*x
			foot.append(Vector3(x*(_width(-1.984,r)-0.056),_belt(-1.984,r)+0.004+arc*(0.043 if r else 0.058),-1.984))
		f.strip("trim",lower_edge,foot,Vector3.UP)
	if rear:
		var foot: Array = []
		for pos: Vector3 in lower:
			foot.append(Vector3(pos.x*0.96,0.865,0.844-0.065*absf(pos.x)))
		f.strip("paint",lower_edge,foot,Vector3.BACK)

static func _ends(f: Panels,r: bool) -> void:
	# The hood returns at a shallow radius into the shoulder, instead of a
	# separate intersecting plate. Leave the lamp mounts just ahead of fascia.
	var hood := []
	for z: float in [-2.845,-2.791,-2.655,-2.39,-2.18,-2.01,-1.984]:
		hood.append(Vector3(z,_belt(z,r)+0.004,_width(z,r)-0.056))
	# Original stamped hood profile. Ridges are part of the presswork,
	# not intersecting strips; they dissolve at the leading edge and cowl.
	var prev_hood: Array = []
	for q: Vector3 in hood:
		var section: Array = []
		var z_fade := smoothstep(-2.845,-2.66,q.x)*(1.0-smoothstep(-2.23,-1.984,q.x))
		for x: float in [-1.0,-0.90,-0.73,-0.62,-0.55,-0.45,0.0,0.45,0.55,0.62,0.73,0.90,1.0]:
			var ridge := maxf(0,1-absf(absf(x)-0.62)/0.17)
			var raise := ridge*(0.023 if r else 0.012) + (1.0-smoothstep(0.41,0.55,absf(x)))*(0.023 if r else 0.0)
			var y := q.y+(1-x*x)*(0.043 if r else 0.058)+raise*z_fade
			section.append(Vector3(q.z*x,y,q.x))
		if not prev_hood.is_empty(): f.strip("paint",prev_hood,section,Vector3.UP)
		prev_hood=section
	for rear: bool in [false,true]:
		var dir := 1.0 if rear else -1.0
		var z := 0.841 if rear else -2.843
		var height := _belt(z,r)+0.002
		var rows := [Vector3(0.28,0.63,0.037),Vector3(0.33,0.72,0.055),Vector3(0.43,0.74,0.052),
			Vector3(0.55,0.77,0.006),Vector3(0.69,0.78,0.001),Vector3(height-0.041,_width(z,r),0.0),Vector3(height,_width(z,r)-0.05,-0.011)]
		var prev := []
		for i in rows.size():
			var row: Vector3 = rows[i]
			# Only the protruding bumper (not lamp sockets, glass or axle
			# locations) differs. Its extent realizes the spec length once
			# the unmodified M9 wheelbase scale is applied.
			if rear and i==1:
				row.z = (4.16/(2.60/2.40) if r else 3.99/(2.51/2.40))-2.898-z
			var next := []
			for x: float in [-1.0,-0.87,-0.59,0.0,0.59,0.87,1.0]:
				var arc := 1-x*x
				var roundness := 0.029 if r else 0.043
				# Return the end cap into the top and side loft. The final
				# strip shares the crowned hood edge (no see-through slot).
				var crown := (0.020 if rear else (0.043 if r else 0.058)) if i==rows.size()-1 else 0.012
				var inset := row.z - roundness*pow(absf(x),3.0)
				if i==rows.size()-1: inset = 0.002
				next.append(Vector3(x*row.y,row.x+crown*arc,z+dir*inset))
			if i>0:
				f.strip("trim" if i<=2 else "paint",prev,next,Vector3(0,0.0,dir))
				for side_index in [0,next.size()-1]:
					var sign_x := -1.0 if side_index==0 else 1.0
					var side_at := _width(z,r)-0.003
					var a: Vector3 = prev[side_index]
					var b: Vector3 = next[side_index]
					var side_z := (0.818 if rear else -2.818)
					var ya := maxf(a.y,_edge_y(side_z,r))
					var yb := maxf(b.y,_edge_y(side_z,r))
					f.quad("trim" if i<=2 else "paint",a,b,Vector3(sign_x*side_at,yb,side_z),Vector3(sign_x*side_at,ya,side_z),Vector3(sign_x,0,dir*0.2))
			prev = next
		if not rear:
			# Inset grille openings and ribs. Their end profiles are smaller
			# than the fascia, keeping existing active lamps visible at night.
			var face_z := -2.868
			f.quad("grille",Vector3(-0.44,0.635,face_z),Vector3(-0.39,0.515,face_z-0.006),Vector3(0.39,0.515,face_z-0.006),Vector3(0.44,0.635,face_z),Vector3.FORWARD)
			# A thin inset brightwork rim frames the grille; real light
			# facets animate separately on the original equipment mounts.
			f.blade("brushed",Vector3(-0.447,0.641,face_z),Vector3(0.447,0.641,face_z),0.015,0.010,Vector3.FORWARD)
			if r:
				for j in 7:
					var x := -0.318+j*0.106
					f.blade("brushed",Vector3(x,0.526,-2.880),Vector3(x,0.624,-2.874),0.024,0.010,Vector3.FORWARD)
			else:
				for j in 3:
					var y := 0.540+j*0.029
					f.blade("brushed",Vector3(-0.38,y,-2.878),Vector3(0.38,y,-2.878),0.011,0.010,Vector3.FORWARD)
		else:
			# A stepped tailgate sash links the two existing lamp clusters;
			# use bright edging on the crossover, durable satin on the SUV.
			f.blade("trim",Vector3(-0.57,0.773,0.866),Vector3(0.57,0.773,0.866),0.039,0.018,Vector3.BACK)
			if not r:
				f.blade("brushed",Vector3(-0.51,0.788,0.876),Vector3(0.51,0.788,0.876),0.009,0.009,Vector3.BACK)
			f.quad("trim",Vector3(-0.27,0.515,0.864),Vector3(-0.28,0.617,0.861),Vector3(0.28,0.617,0.861),Vector3(0.27,0.515,0.864),Vector3.BACK)
			f.quad("brushed",Vector3(-0.218,0.525,0.866),Vector3(-0.22,0.605,0.865),Vector3(0.22,0.605,0.865),Vector3(0.218,0.525,0.866),Vector3.BACK)
	# Close the short rear deck from the belt to the greenhouse.
	_crown(f,"paint",[Vector3(0.71,0.911,_width(0.71,r)-0.056),Vector3(0.839,_belt(0.839,r)+0.004,_width(0.839,r)-0.056)],0.020)

static func _details(f: Panels,door: Panels,r: bool) -> void:
	for s: float in [-1.0,1.0]:
		var side := Vector3(s,0,0)
		# Recess near wheel openings; leave arches open for moving wheels.
		f.blade("trim",Vector3(s*0.788,0.286,-1.91),Vector3(s*0.788,0.286,-0.48),0.055 if r else 0.028,0.037,side)
		var target := door if s > 0.0 else f
		# A pressed shoulder swage catches sky light without a decal/texture.
		for span in [[-1.955,-0.695],[-0.65,0.46]]:
			var z1: float = span[0]
			var z2: float = span[1]
			var owner := target if z1<-1.0 else f
			var y1 := 0.735 if r else 0.716+0.046*(z1+1.955)
			var y2 := 0.735 if r else 0.716+0.046*(z2+1.955)
			var a1 := Vector3(s*(_width(z1,r)-0.006),y1,z1)
			var a2 := Vector3(s*(_width(z2,r)-0.006),y2,z2)
			var lift := Vector3(s*0.004,0.015,0)
			owner.quad("paint",a1,a2,a2+lift,a1+lift,Vector3(s,0.45,0))
			owner.quad("paint",a1+lift,a2+lift,a2+Vector3.UP*0.023,a1+Vector3.UP*0.023,Vector3(s,-0.45,0))
		target.blade("trim",Vector3(s*0.75,0.978,-1.87),Vector3(s*0.853,1.027,-1.82),0.031,0.029,Vector3.UP)
		# Door mirror, shaped into a wedge. A cap/face plus dark lower lip
		# preserves a compact silhouette and keeps the glass visibly recessed.
		var a := Vector3(s*0.845,1.005,-1.87)
		var b := Vector3(s*0.943,1.013,-1.90)
		var c := Vector3(s*0.957,1.087,-1.89)
		var d := Vector3(s*0.848,1.101,-1.84)
		var offset := Vector3(0,0,0.094)
		target.quad("paint",a,b,c,d,Vector3.FORWARD)
		target.quad("roof",d,c,c+offset,d+offset,Vector3.UP)
		target.quad("trim",c,b,b+offset,c+offset,side)
		target.quad("trim",b,a,a+offset,b+offset,Vector3.DOWN)
		target.quad("brushed",b+offset,a+offset,d+offset,c+offset,Vector3.BACK)
		# Integral rack / contrasting two-tone upper body, fictional rather
		# than copied branding. Roof attachments stay inside overall height.
		var rail_x := s*(0.585 if r else 0.563)
		var rail_y := 1.524
		for z: float in [-1.46,0.17]:
			f.blade("trim",Vector3(rail_x,1.485,z),Vector3(rail_x,rail_y,z),0.072,0.072,Vector3.FORWARD)
		f.blade("trim" if r else "brushed",Vector3(rail_x,rail_y,-1.51),Vector3(rail_x,rail_y,0.215),0.044,0.030,Vector3.UP)
	if r:
		for z: float in [-1.34,-0.63,0.06]:
			f.blade("trim",Vector3(-0.59,1.525,z),Vector3(0.59,1.525,z),0.039,0.028,Vector3.UP)
		# Spare with three concentric bevels, shallow axial stack; the wheel's
		# cap sits inside the overall tail envelope rather than extending it.
		var center := Vector3(-0.27,1.075,0.755)
		var spec := [Vector2(0.160,0.032),Vector2(0.221,0.057),Vector2(0.226,0.108),Vector2(0.201,0.139),Vector2(0.135,0.145),Vector2(0.113,0.135)]
		for j in spec.size()-1:
			var arow: Vector2 = spec[j]
			var brow: Vector2 = spec[j+1]
			for k in 24:
				var aa := TAU*k/24.0
				var bb := TAU*(k+1)/24.0
				var u := Vector3(cos(aa),sin(aa),0)
				var v := Vector3(cos(bb),sin(bb),0)
				f.quad("tyre" if j<4 else "alloy",center+u*arow.x+Vector3.BACK*arow.y,center+v*arow.x+Vector3.BACK*arow.y,
					center+v*brow.x+Vector3.BACK*brow.y,center+u*brow.x+Vector3.BACK*brow.y,u+Vector3.BACK)
				if j==spec.size()-2:
					f.tri("alloy",center+Vector3.BACK*(brow.y+0.014),center+u*brow.x+Vector3.BACK*brow.y,center+v*brow.x+Vector3.BACK*brow.y,Vector3.BACK)
