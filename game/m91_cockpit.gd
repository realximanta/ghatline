extends RefCounted
## Original RHD cabin models. Coordinates are unscaled Kaveri metres; car
## dimensions are applied by the M9 body mount. No input, physics or colliders.
## All fixed trim/seat parts are baked into one cached six-surface mesh per car.
const Finish = preload("res://m91_vehicle_finish.gd")
const ROLES := [&"dash", &"seat", &"trim", &"brushed", &"stitch", &"accent"]
const SPEED_ARC_END := 180.0
const ARC_START := -224.0
const ARC_WIDTH := 268.0
const CLOCK_Y := 0.987
const CLOCK_Z := -2.145
static var _cabins := {}
static var _hand_mesh: ArrayMesh

static func build(vehicle_id: String) -> Node3D:
	var id := vehicle_id if vehicle_id in ["kaveri", "nilgiri", "satpura", "konkan"] else "kaveri"
	var cabin := Node3D.new()
	cabin.name = &"M91Cockpit"
	if not _cabins.has(id):
		_cabins[id] = _bake(id)
	var shell := MeshInstance3D.new()
	shell.name = &"CabinFittings"
	shell.mesh = _cabins[id]
	cabin.add_child(shell)
	# Needles live below the existing active cluster overlay; never invent values.
	if not _hand_mesh:
		var hand := _brush(Finish.mat(&"headlamp"))
		_tri(hand, Vector3(-0.010,-0.002,0),Vector3(0.048,0,0),
				Vector3(-0.010,0.002,0),Vector3.BACK)
		_hand_mesh = ArrayMesh.new()
		hand.commit(_hand_mesh)
	for i in 2:
		var marker := MeshInstance3D.new()
		marker.name = "SpeedNeedle" if i == 0 else "TachNeedle"
		marker.mesh = _hand_mesh
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.position = Vector3(0.248 if i == 0 else 0.432,CLOCK_Y,CLOCK_Z+0.015)
		cabin.add_child(marker)
	update_instruments(cabin,0,0,7000)
	return cabin

static func update_instruments(cabin: Node3D, speed_mps: float, rpm: float, redline: float) -> void:
	if not is_instance_valid(cabin):
		return
	var speed := clampf(absf(speed_mps)*3.6/SPEED_ARC_END,0,1)
	var revs := clampf(rpm/maxf(redline,1.0),0,1)
	# Clockwise across the dial viewed from the driver's seat (+Z).
	cabin.get_child(1).rotation.z = deg_to_rad(-ARC_START-speed*ARC_WIDTH)
	cabin.get_child(2).rotation.z = deg_to_rad(-ARC_START-revs*ARC_WIDTH)

static func _bake(id: String) -> ArrayMesh:
	var paints: Array[SurfaceTool] = []
	for role in ROLES:
		paints.append(_brush(Finish.mat(role,id)))
	var pad := paints[0]; var cloth := paints[1]; var recess := paints[2]
	var satin := paints[3]; var stitch := paints[4]; var accent := paints[5]
	var sport := id == "konkan"; var trail := id == "satpura"; var cross_v := id == "nilgiri"
	var key := 2 if trail else (1 if cross_v else (3 if sport else 0))
	# Swept dash: longitudinal rolls flow through the centre, the driver visor
	# rises out of the top skin. Recess the surface behind the gauges and wheel.
	var x_sections := [-0.782,-0.745,-0.62,-0.47,-0.27,-0.09,0.068,0.14,0.19,0.33,0.49,0.535,0.59,0.69,0.754,0.782]
	for i in range(x_sections.size()-1):
		var xa: float = x_sections[i]; var xb: float = x_sections[i+1]
		var aa := _dash_section(xa,key); var bb := _dash_section(xb,key)
		for j in range(aa.size()-1):
			var norm := Vector3.UP if j <= 2 else (Vector3(0,0.38,1.0) if j == 3 else Vector3.BACK)
			_quad(pad,aa[j],aa[j+1],bb[j+1],bb[j],norm)
		if i == 0 or i == x_sections.size()-2:
			var ring := aa if i == 0 else bb
			for j in range(1,ring.size()-1):
				_tri(pad,ring[0],ring[j],ring[j+1],Vector3.LEFT if i==0 else Vector3.RIGHT)
	# Narrow reveal follows the brow and stays below the windscreen.
	for i in range(7):
		var a := -0.74+i*0.101; var b := a+0.101
		var ra := _dash_section(a,key); var rb := _dash_section(b,key)
		_bar(accent,ra[4]+Vector3(0,-0.047,0.004),rb[4]+Vector3(0,-0.047,0.004),0.009,0.007)
	for x in [0.248,0.432]:
		var centre := Vector3(x,CLOCK_Y,CLOCK_Z)
		_disc(satin,centre,0.077,0.012,24)
		_disc(recess,centre+Vector3(0,0,0.0075),0.069,0.006,24)
		for mark in 15:
			var a := deg_to_rad(-ARC_START-ARC_WIDTH*mark/14.0)
			var t := Vector3(cos(a),sin(a),0)
			var zoff := Vector3(0,0,0.011)
			_bar(stitch,centre+zoff+t*(0.048 if mark%2==0 else 0.055),centre+zoff+t*0.061,0.0028,0.0018)
		_disc(satin,centre+Vector3(0,0,0.017),0.006,0.005,10)
	# The two gauge rings sit inside an arced hood, not on top of the wheel.
	for i in range(12):
		var x0 := 0.142+i*0.033; var x1 := x0+0.033
		var h0 := 1.044+sqrt(maxf(0,1.0-pow((x0-0.34)/0.203,2.0)))*0.032
		var h1 := 1.044+sqrt(maxf(0,1.0-pow((x1-0.34)/0.203,2.0)))*0.032
		_quad(pad,Vector3(x0,h0,-2.25),Vector3(x0,h0,-2.127),Vector3(x1,h1,-2.127),Vector3(x1,h1,-2.25),Vector3.UP)
		_quad(recess,Vector3(x0,h0,-2.127),Vector3(x1,h1,-2.127),Vector3(x1,h1-0.008,-2.127),Vector3(x0,h0-0.008,-2.127),Vector3.BACK)
	# Vent families: twin round nozzles, ribbon slots, rugged cassettes, or
	# elliptic turbine registers. All are real openings suggested with depth.
	var vent_z := -1.93
	if cross_v:
		for x in [-0.48,-0.12]:
			_slot(recess,satin,Vector3(x,0.89,vent_z),Vector2(0.267,0.069),false)
	elif trail:
		for x in [-0.65,-0.08]:
			_slot(recess,satin,Vector3(x,0.902,vent_z),Vector2(0.156,0.112),true)
		_bar(satin,Vector3(-0.51,0.84,-1.93),Vector3(-0.27,0.84,-1.93),0.024,0.027)
		for x in [-0.51,-0.27]:
			_bar(recess,Vector3(x,0.84,-1.975),Vector3(x,0.84,-1.93),0.037,0.038)
	else:
		for x in [-0.64,-0.128,0.012]:
			var r := 0.046 if sport else 0.051
			var c := Vector3(x,0.886,vent_z)
			_disc(satin,c,r,0.015,20)
			_disc(recess,c+Vector3(0,0,0.009),r-0.006,0.010,20)
			for j in [-1,0,1]:
				_box(satin,c+Vector3(0,j*0.015,0.016),Vector3((r-0.011)*(1.7 if j!=0 else 2.0),0.004,0.005))
	# Recessed glove box seam and latch, console with gaiter + one shaped knob.
	_box(recess,Vector3(-0.40,0.745,-1.934),Vector3(0.48,0.008,0.007))
	_box(satin,Vector3(-0.39,0.727,-1.918),Vector3(0.083,0.013,0.020))
	_loft_y(pad,Vector3(0,0,-1.50),[
		[0.19,0.115,0.40,0.0],[0.34,0.112,0.37,-0.01],[0.38,0.089,0.34,-0.02]],0.45)
	_loft_y(recess,Vector3(0,0,-1.59),[
		[0.376,0.080,0.096,0.0],[0.397,0.077,0.088,0.0],[0.443,0.023,0.031,0.0]],0.65)
	_loft_y(satin,Vector3(0,0,-1.59),[[0.437,0.012,0.012,0],[0.499,0.010,0.010,0.006]],1.0)
	_loft_y(pad,Vector3(0,0,-1.59),[[0.482,0.021,0.026,0.006],[0.498,0.034,0.038,0.006],[0.521,0.033,0.036,0.006],[0.534,0.020,0.022,0.006]],0.85)
	# Passenger seat locates the existing passenger pelvis at y=.48, z=-1.19.
	# Backrests and headrests lean away, behind the occupant and camera.
	for x in [-0.36,0.34]:
		_front_seat(cloth,pad,stitch,accent,x,key)
	# Shallow rear bench with two sewn pads and two head restraints.
	_loft_y(cloth,Vector3(0,0,-0.07),[[0.315,0.63,0.213,0],[0.395,0.674,0.233,0],[0.445,0.64,0.212,0]],0.43)
	_loft_y(cloth,Vector3(0,0,0.19),[[0.424,0.65,0.079,0],[0.68,0.675,0.080,0.032],[0.852,0.572,0.075,0.065]],0.43)
	for x in [-0.36,0.34]:
		_loft_y(pad,Vector3(x,0,0.255),[[0.85,0.105,0.05,0],[0.904,0.123,0.064,0.005],[1.035,0.107,0.055,0.018]],0.65)
	for z in [-0.18,-0.095,-0.01]:
		_box(stitch,Vector3(0,0.447,z),Vector3(1.1,0.004,0.005))
	var mesh := ArrayMesh.new()
	for st in paints:
		st.index()
		st.commit(mesh)
	return mesh

static func _dash_section(x:float, key:int) -> PackedVector3Array:
	var xx := absf(x)/0.782
	var hood := clampf(1.0-absf(x-0.34)/0.23,0,1)
	var level := 0.975-0.038*pow(xx,3.0)+(0.012 if key==2 else 0.0)
	var z := -1.965-0.040*xx-0.22*smoothstep(0.0,0.30,hood)
	return PackedVector3Array([Vector3(x,level-0.01,-2.40+0.095*xx),Vector3(x,level+0.010,-2.33+0.085*xx),
		Vector3(x,level+0.018+0.025*hood,-2.255+0.020*xx),Vector3(x,level+0.010+0.039*hood,z-0.09),
		Vector3(x,level-0.020+0.055*hood,z),Vector3(x,0.795,z+0.014),Vector3(x,0.698,z-0.065)])

static func _front_seat(cloth:SurfaceTool,pad:SurfaceTool,thread:SurfaceTool,accent:SurfaceTool,x:float,key:int) -> void:
	var side_w := 0.235 if key!=3 else 0.242
	_loft_y(pad,Vector3(x,0,-1.224),[[0.287,0.187,0.204,0],[0.352,side_w,0.257,-0.018],[0.41,side_w,0.261,-0.018],[0.446,0.209,0.241,-0.017]],0.48)
	_loft_y(cloth,Vector3(x,0,-1.234),[[0.423,0.184,0.215,0],[0.451,0.183,0.214,0],[0.462,0.160,0.195,0]],0.5)
	_loft_y(cloth,Vector3(x,0,-0.983),[[0.428,0.194,0.073,0],[0.572,side_w,0.077,0.014],[0.802,0.215,0.072,0.055],[0.934 if key!=3 else 0.978,0.157,0.060,0.090]],0.55)
	for side_f in [-1.0,1.0]:
		var s := float(side_f)
		_loft_y(pad,Vector3(x+s*0.175,0,-0.995),[[0.448,0.034,0.089,0],[0.60,0.042,0.079,0.023],[0.78,0.034,0.078,0.067],[0.89,0.018,0.046,0.091]],0.70)
		_bar(thread,Vector3(x+s*0.147,0.462,-1.405),Vector3(x+s*0.147,0.462,-1.077),0.004,0.004)
		_bar(thread,Vector3(x+s*0.128,0.546,-1.054),Vector3(x+s*0.122,0.850,-0.982),0.0035,0.004)
		_box(pad,Vector3(x+s*0.069,0.969,-0.896),Vector3(0.009,0.105,0.011))
	_loft_y(cloth,Vector3(x,0,-0.881),[[0.979,0.101,0.055,0],[1.010,0.146,0.074,0.002],[1.126,0.145,0.075,0.026],[1.169,0.098,0.048,0.038]],0.65)
	if key in [1,3]:
		for j in 3:
			_box(accent,Vector3(x,0.545+j*0.052,-1.057+j*0.012),Vector3(0.150+j*0.008,0.005,0.004))
	else:
		for j in 3:
			_box(thread,Vector3(x,0.465,-1.35+j*0.066),Vector3(0.217,0.003,0.004))

static func _brush(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st

static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,hint:Vector3) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared()<1e-14: return
	if n.dot(hint)<0.0:
		var swap:=c; c=b; b=swap; n=-n
	n=n.normalized()
	for v in [a,b,c]:
		st.set_normal(n)
		st.add_vertex(v)

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3) -> void:
	_tri(st,a,b,c,hint); _tri(st,a,c,d,hint)

static func _loft_y(st:SurfaceTool,p:Vector3,rings:Array,power:float) -> void:
	const SIDES := 16
	var last := PackedVector3Array()
	for k in rings.size():
		var row: Array = rings[k]; var verts := PackedVector3Array()
		var centre := p+Vector3(0,float(row[0]),float(row[3]))
		for i in SIDES:
			var angle := TAU*i/SIDES
			var x := cos(angle); var z := sin(angle)
			verts.append(centre+Vector3(signf(x)*pow(absf(x),power)*float(row[1]),0,signf(z)*pow(absf(z),power)*float(row[2])))
		for i in SIDES:
			var j := (i+1)%SIDES
			if k == 0: _tri(st,centre,verts[i],verts[j],Vector3.DOWN)
			if k > 0:
				var n := (verts[i]+verts[j])*0.5-centre
				_quad(st,last[i],verts[i],verts[j],last[j],n)
			if k == rings.size()-1: _tri(st,centre,verts[j],verts[i],Vector3.UP)
		last=verts

static func _box(st:SurfaceTool,p:Vector3,dim:Vector3) -> void:
	var mesh:=BoxMesh.new(); mesh.size=dim
	st.append_from(mesh,0,Transform3D(Basis.IDENTITY,p))

static func _bar(st:SurfaceTool,a:Vector3,b:Vector3,w:float,h:float) -> void:
	var axis := (b-a).normalized()
	var up := Vector3.UP if absf(axis.y)<0.95 else Vector3.BACK
	var mesh:=BoxMesh.new(); mesh.size=Vector3(w,h,a.distance_to(b))
	st.append_from(mesh,0,Transform3D(Basis.looking_at(axis,up),(a+b)*0.5))

static func _disc(st:SurfaceTool,p:Vector3,r:float,d:float,sides:int) -> void:
	var mesh:=CylinderMesh.new(); mesh.top_radius=r; mesh.bottom_radius=r
	mesh.height=d; mesh.radial_segments=sides; mesh.rings=0
	st.append_from(mesh,0,Transform3D(Basis(Vector3.RIGHT,PI*0.5),p))

static func _slot(recess:SurfaceTool,satin:SurfaceTool,p:Vector3,dim:Vector2,crossed:bool) -> void:
	_box(satin,p,Vector3(dim.x+0.012,dim.y+0.010,0.014))
	_box(recess,p+Vector3(0,0,0.009),Vector3(dim.x,dim.y,0.014))
	for i in 3:
		_box(satin,p+Vector3(0,(i-1)*dim.y/4.1,0.020),Vector3(dim.x-0.013,0.004,0.006))
	if crossed:
		for s in [-1,1]:
			_box(satin,p+Vector3(s*dim.x*0.24,0,0.023),Vector3(0.005,dim.y-0.012,0.005))
