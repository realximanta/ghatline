extends RefCounted
## Android-only fleet finishes. Shape changes and overlays are Kaveri-specific.
## Packed meshes, shared materials, no probes or scene texture reads.
const Coat = preload("res://visual/android_m4_lacquer.gdshader")
const Bodywork = preload("res://android_m3_car.gd")
const Alps = preload("res://alps.gd")
static var _metal: ShaderMaterial
static var _roof: ShaderMaterial
static var _rear_glass: StandardMaterial3D
static var _details: ArrayMesh
static var _lenses: ArrayMesh
static var _contact: PlaneMesh
static var _fleet_finishes: Dictionary = {}
# Source geometry remains frozen; generated variants reuse the same surface
# slots, material identities and draw counts for every return to this car.
static var _press_cache := {}
const Hatch = preload("res://m91_hatch_shells.gd")

static func install(road: Node3D) -> void:
	if not road.android_drive:
		return
	if road.selected_vehicle != "kaveri":
		_install_fleet_finish(road)
		return
	var exterior: Node3D = road.m91_exterior
	if not is_instance_valid(exterior) or exterior.has_node("RallyFinish"):
		return
	if not _metal:
		_metal = _coat(Color("#AD3712"), 0.54)
		_roof = _coat(Color("#202C30"), 0.38)
		_rear_glass = StandardMaterial3D.new()
		# Dark cabin transmits only a little light from outside. The actual sky
		# radiance still reads in the upper edge of the curved rear glass.
		_rear_glass.albedo_color = Color("#34484bc5")
		_rear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rear_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_rear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_rear_glass.roughness = 0.23
		_rear_glass.metallic = 0.05
		_rear_glass.metallic_specular = 0.43
		_details = _pressed("RearPressing",_rear_details(),Vector3.ZERO)
		_lenses = _pressed("TailLightBlades",_light_blades(),Vector3.ZERO)
		_contact = _contact_plane()
	# Fit the upper body, actual rear window and hinged front door with the
	# same forming die. The moving pane uses its REST offset, not the current
	# door angle/window travel. Nothing changes collision or cockpit hardpoints.
	for part in ["PressedBody","FixedGlazing","AlpineCoachwork","HighMountStopLight"]:
		var node := exterior.get_node_or_null(part) as MeshInstance3D
		if node:
			node.mesh = _pressed(part,node.mesh,Vector3.ZERO)
	var door_skin: MeshInstance3D = road.m91_door_skin.get_node("DoorShell")
	door_skin.mesh = _pressed("DoorShell",door_skin.mesh,Hatch.PIVOT)
	road.glass.mesh = _pressed("SlidingGlass",road.glass.mesh,Hatch.PIVOT+Hatch.PANE)
	# Surface overrides on instances (including the working driver door), not
	# on fleet-wide cached meshes. Windscreen clarity is intentionally unaltered.
	for shell: MeshInstance3D in [exterior.get_node("PressedBody"),
			road.m91_door_skin.get_node("DoorShell"), exterior.get_node("FixedGlazing")]:
		for i in shell.mesh.get_surface_count():
			match shell.mesh.surface_get_name(i):
				"paint": shell.set_surface_override_material(i,_metal)
				"roof": shell.set_surface_override_material(i,_roof)
				"glass_rear": shell.set_surface_override_material(i,_rear_glass)
	# M3's roof overlay also holds the lip and badge. Tune its local sheen
	# without recoloring those different vertices or touching the M3 cache.
	var trim := exterior.get_node_or_null("AlpineCoachwork") as MeshInstance3D
	if trim and trim.mesh.get_surface_count() > 0:
		var original := trim.mesh.surface_get_material(0) as StandardMaterial3D
		if original:
			var satin := original.duplicate() as StandardMaterial3D
			satin.roughness = 0.57
			satin.metallic = 0.07
			satin.metallic_specular = 0.28
			trim.set_surface_override_material(0,satin)
	Bodywork._part(exterior,"RallyFinish",_details)
	var lenses := Bodywork._part(exterior,"TailLightBlades",_lenses)
	lenses.material_override = road.brake_lamps[0]
	var projection := GroundContact.new()
	projection.name = "TyreContactShade"
	projection.anchor = road
	projection.mesh = _contact
	projection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exterior.add_child(projection)
	projection.top_level = true
	projection.step()
	_fit_live_lenses(road,exterior)
	# Overall two opaque material overrides, one glazing override, two packed
	# finishing meshes and one alpha card. All existing cameras/wheels remain.

# Existing body, swinging door, glass and trim keep their own geometry. Only
# overlay the three named factory material slots, never the animated lights,
# front pane or cockpit. Shared source materials also serve the desktop game.
static func _install_fleet_finish(road: Node3D) -> void:
	var id: String = road.selected_vehicle
	if id not in ["nilgiri","satpura","konkan"] or not is_instance_valid(road.m91_exterior):
		return
	var panels: Array[MeshInstance3D] = []
	for child in road.m91_exterior.get_children():
		if child is MeshInstance3D: panels.append(child)
	if road.m91_door_skin is MeshInstance3D:
		panels.append(road.m91_door_skin)
	elif is_instance_valid(road.m91_door_skin):
		var door_shell := road.m91_door_skin.get_node_or_null("DoorShell") as MeshInstance3D
		if door_shell: panels.append(door_shell)
	for panel in panels:
		var mesh := panel.mesh as ArrayMesh
		if not mesh: continue
		for i in mesh.get_surface_count():
			var role := mesh.surface_get_name(i)
			if role not in ["paint","roof","glass_rear"]: continue
			var source := mesh.surface_get_material(i) as StandardMaterial3D
			if not source: continue
			var key := id + "/" + role
			if not _fleet_finishes.has(key):
				var finish: Material
				if role == "paint":
					# Nilgiri: glossy teal; Satpura: quieter olive; Konkan:
					# rich garnet. Preserve the original model pigment verbatim.
					var gloss := .31 if id == "satpura" else (.55 if id == "konkan" else .47)
					finish = _coat(source.albedo_color,gloss)
				else:
					var surface := source.duplicate() as StandardMaterial3D
					if role == "roof":
						# Preserve ivory/textured Satpura versus contrasting dark
						# Nilgiri/Konkan: neither roof should resemble chrome.
						surface.roughness = .53 if id == "satpura" else .35
						surface.metallic = .045
						surface.metallic_specular = .36
					else:
						# Neutral smoked rear; the actual forward view and
						# animated driver's pane stay optically clear.
						surface.albedo_color = Color("40565a72") if id == "satpura" else Color("3b505771")
						surface.roughness = .17
						surface.metallic = 0.0
						surface.metallic_specular = .48
					finish = surface
				finish.resource_name = "M5/Fleet/" + key
				_fleet_finishes[key] = finish
			panel.set_surface_override_material(i,_fleet_finishes[key])

# A progressive shoulder crease and sloping roof/glass, not another trim
# overlay. Stock axle openings and sill/pivot stay dimensionally unchanged.
static func _form(p: Vector3) -> Vector3:
	var height := smoothstep(.75,1.54,p.y)
	var tail := smoothstep(-1.08,.63,p.z)
	var bow := smoothstep(.32,.82,absf(p.x))
	var sidewall := smoothstep(.42,.72,p.y) * (1.0-smoothstep(.82,1.04,p.y))
	var nose := 1.0-smoothstep(-2.88,-2.03,p.z)
	var arch := maxf(1.0-smoothstep(.10,.68,absf(p.z)),1.0-smoothstep(.10,.68,absf(p.z+2.4)))
	var q := p
	# Pull the roof's outer edges inward and let the solid C-pillars lean over
	# the rear seat. Central roof peak stays near the real model height.
	q.x *= 1.0-height*(.075+.075*tail)
	q.x += signf(p.x)*sidewall*bow*(.010*arch-.022*(1.0-arch))
	q.y -= height*(.050*bow+.064*tail)
	q.y -= nose*bow*.020*smoothstep(.60,.78,p.y)
	q.z -= .205*height*tail + .115*bow*bow*smoothstep(.34,.88,p.z)
	q.z += .045*bow*bow*nose*smoothstep(.37,.63,p.y)
	# Slight convexity across the centre of the liftgate skin. Preserve the
	# stated envelope: raise definition by drawing the corners inward, not by
	# sticking geometry outside the bumper.
	q.z -= .026*bow*smoothstep(.50,.83,p.z)*smoothstep(.37,.63,p.y)
	return q

static func _pressed(key: String, source: ArrayMesh, origin: Vector3) -> ArrayMesh:
	if _press_cache.has(key): return _press_cache[key]
	var model := ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var count := points.size()
		var h := .003
		for j in count:
			var p := points[j]+origin
			var c := _form(p)
			# Correct specular highlights on the reshaped panel with the
			# inverse-transposed deformation derivative, including seams.
			if normals.size() == count:
				var jac := Basis((_form(p+Vector3.RIGHT*h)-c)/h,
					(_form(p+Vector3.UP*h)-c)/h,(_form(p+Vector3.BACK*h)-c)/h)
				normals[j] = (jac.inverse().transposed()*normals[j]).normalized()
			points[j] = c-origin
		arrays[Mesh.ARRAY_VERTEX] = points
		if normals.size() == count: arrays[Mesh.ARRAY_NORMAL] = normals
		model.add_surface_from_arrays(source.surface_get_primitive_type(i),arrays)
		model.surface_set_material(i,source.surface_get_material(i))
		model.surface_set_name(i,source.surface_get_name(i))
	model.resource_name = "M5/ShapedKaveri/"+key
	_press_cache[key] = model
	return model

# The eight equipment lights retain their original animated materials.
# Seat the four rear optics in the new hatch radius; on car switch restore
# exactly what this car borrowed from the scene's shared electrical system.
static func _fit_live_lenses(road: Node3D, exterior: Node3D) -> void:
	var restore: Array = []
	for item in road.kit.get_children():
		var n := item as MeshInstance3D
		if not n or not n.has_meta(&"m91_optics") or n.position.z < 0: continue
		restore.append([n,n.transform])
		var side := signf(n.position.x)
		var p := n.position
		p = _form(p)
		n.position = p
		n.rotate_y(side*.34)
		n.scale *= Vector3(1.04,.46,.66)
	for item in road.body.get_children():
		var n := item as MeshInstance3D
		if n and n.mesh is PrimitiveMesh and n.mesh.material in road.brake_lamps:
			restore.append([n,n.transform])
			n.position = _form(n.position)
			n.rotate_y(signf(n.position.x)*.30)
			n.scale *= Vector3(1.,.45,.80)
	# Before the first simulation tick the equipment material is plain white.
	# Initialize once only; electrical/braking state drives all subsequent ticks.
	if road.kit.clock == 0.0:
		for i in road.kit.lamps.size():
			road.kit.lamps[i].albedo_color = Color("647477") if i % 2 == 0 else Color("611716")
			road.kit.indicators[i].albedo_color = Color("733920")
	exterior.tree_exiting.connect(func() -> void:
		for saved in restore:
			if is_instance_valid(saved[0]): saved[0].transform = saved[1]
	,CONNECT_ONE_SHOT)

static func _coat(color: Color, amount: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Coat
	mat.set_shader_parameter("pigment", color)
	mat.set_shader_parameter("lacquer_amount", amount)
	return mat

# This card stays on the route rather than rising with the suspension. It is
# deliberately hidden on unmodelled grass, where road altitude ≠ visible terrain.
class GroundContact extends MeshInstance3D:
	var anchor: Node3D
	func _physics_process(_dt: float) -> void:
		step()
	func step() -> void:
		var p: Vector3 = anchor.sim.position
		var s := Alps.station(p)
		var off := Alps.offset_at(p,s)
		var paved := absf(off) < 4.7
		var gravel := absf(off-Alps.spur(s)) < 3.5 and Alps.spur(s)>0.0
		visible = (paved or gravel) and not anchor.cockpit and not anchor.bonnet
		if not visible: return
		var yaw: float = anchor.sim.yaw
		var grade := Alps.slope(p,yaw)
		# Road rendering uses five-metre chords, plus at most 55 mm markings.
		var y := Alps.altitude(s) + (0.063 if paved else 0.01)
		var plane_basis := Basis.from_euler(Vector3(grade,yaw,0.0))
		global_transform = Transform3D(plane_basis,Vector3(p.x,y,p.z) + plane_basis*Vector3(0,0,-1.20))

static func _contact_plane() -> PlaneMesh:
	var size := Vector2(2.15,4.12)
	var tex := Image.create(64,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var side := absf((x+0.5)/64.0-0.5)*size.x
			var along := absf((y+0.5)/128.0-0.5)*size.y
			# One faint ellipse under the floor. Only the four patches at the
			# real axle positions should read as deep shadow, not a dark slab.
			var hull := Vector2(side/.77,along/1.78).length()
			var patch := Vector2((side-.735)/.215,(along-1.20)/.335).length()
			var shade := minf(0.47,0.19*(1.0-smoothstep(0.20,1.0,hull)) +
				0.43*(1.0-smoothstep(0.035,1.0,patch)))
			tex.set_pixel(x,y,Color(.06,.072,.085,shade))
	tex.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = ImageTexture.create_from_image(tex)
	mat.render_priority = -2
	var quad := PlaneMesh.new()
	quad.size = size
	quad.material = mat
	return quad

# Wheel housings, a single stamped tailgate garnish and contrasting lamp
# surrounds give these parts real depth, not a picture glued to the bumper.
static func _rear_details() -> ArrayMesh:
	var st := Bodywork._surface(Bodywork._paint(.44,.29))
	var shade := Color("#171F23")
	var metal := Color("#95A6A7")
	for side in [-1.0,1.0]:
		for axle in [-2.40,0.0]:
			for i in 14:
				var a := PI*i/14.0; var b := PI*(i+1)/14.0
				var p := Vector3(float(side)*.78,.316+.344*sin(a),axle+.344*cos(a))
				var q := Vector3(float(side)*.78,.316+.344*sin(b),axle+.344*cos(b))
				var inset := Vector3(-.23*float(side),0,0)
				Bodywork._quad(st,p,q,q+inset,p+inset,shade,Vector3(0,-sin(a),-cos(a)))
		# Recessed satin band. The red light blades above follow the real brake.
		for i in 10:
			var a := _tail(float(side),i/10.0); var b := _tail(float(side),(i+1)/10.0)
			Bodywork._quad(st,a[0],b[0],b[2],a[2],Color("#242D30"),Vector3.BACK)
			Bodywork._quad(st,a[2],b[2],b[2]+Vector3(0,-.009,-.002),
				a[2]+Vector3(0,-.009,-.002),metal,Vector3.BACK)
		# Reflectors recessed into bumper, not powered lights.
		var x := .605*float(side)
		Bodywork._quad(st,Vector3(x-.072,.401,.911),Vector3(x+.072,.401,.911),
			Vector3(x+.067,.382,.911),Vector3(x-.067,.382,.911),Color("#B63C31"),Vector3.BACK)
	# Raised reveal catches and loses light as the camera rounds the car.
	# Four rings turn the central plate pocket from a flat grey block into
	# a pressed panel with a shadow line, return and dark gasket.
	var plate_loops := [
		Vector4(.339,.095,.891,.029),Vector4(.326,.087,.905,.027),
		Vector4(.293,.076,.901,.019),Vector4(.261,.064,.900,.013)]
	for i in 32:
		var a := TAU*i/32.; var b := TAU*(i+1)/32.
		for j in 3:
			Bodywork._quad(st,_pocket(plate_loops[j],a),_pocket(plate_loops[j],b),
				_pocket(plate_loops[j+1],b),_pocket(plate_loops[j+1],a),
				[Color("#903718"),Color("#702e1e"),shade][j],Vector3.BACK)
	# Rubber glass edge and functional-looking rear wiper are mounted on
	# the same curved screen, not a billboard. Both are opaque, one draw.
	var rear := true
	for i in 20:
		var a := lerpf(-.80,.80,i/20.); var b := lerpf(-.80,.80,(i+1)/20.)
		var up := Vector3(0,0,.006)
		Bodywork._quad(st,Hatch._wind(false,rear,a,.122)+up,Hatch._wind(false,rear,b,.122)+up,
			Hatch._wind(false,rear,b,.140)+up,Hatch._wind(false,rear,a,.140)+up,shade,Vector3.BACK)
	for i in 10:
		var t0 := float(i)/10.; var t1 := float(i+1)/10.
		var a := lerpf(-.50,.28,t0); var b := lerpf(-.50,.28,t1)
		var h0 := .20+.085*t0; var h1 := .20+.085*t1
		var lift := Vector3(0,.002,.010)
		Bodywork._quad(st,Hatch._wind(false,rear,a,h0)+lift,Hatch._wind(false,rear,b,h1)+lift,
			Hatch._wind(false,rear,b,h1+.018)+lift,Hatch._wind(false,rear,a,h0+.018)+lift,
			Color("#293236"),Vector3.BACK)
	# Opaque stamped nose of the undertray; three quiet longitudinal ribs.
	for x in [-.27,0.0,.27]:
		Bodywork._quad(st,Vector3(x-.012,.323,.908),Vector3(x+.012,.323,.908),
			Vector3(x+.009,.272,.877),Vector3(x-.009,.272,.877),shade,Vector3.BACK)
	st.index()
	return st.commit()

# Rounded-rectangle polar sampling, with a quieter crown towards both corners.
static func _pocket(r: Vector4, angle: float) -> Vector3:
	var x := cos(angle); var y := sin(angle)
	return Vector3(r.x*signf(x)*pow(absf(x),.46),.553 + r.y*signf(y)*pow(absf(y),.46),
		r.z - r.w*pow(absf(x),3.0))

static func _tail(side: float, t: float) -> PackedVector3Array:
	var x := lerpf(.205,.79,t)*side
	var z := .907-.015*t-.14*pow(t,5)
	var y := .848+.015*t-.047*pow(t,4)
	return PackedVector3Array([Vector3(x,y,z),Vector3(x,y-.020-.018*t,z+.001),
		Vector3(x,y-.064-.028*t,z)])

static func _light_blades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0,1.0]:
		for i in 10:
			var a := _tail(float(side),i/10.0); var b := _tail(float(side),(i+1)/10.0)
			var lip := Vector3(0,-.008,.003)
			Bodywork._quad(st,a[0]+lip,b[0]+lip,b[1]+lip,a[1]+lip,Color.WHITE,Vector3.BACK)
	st.index()
	return st.commit()
