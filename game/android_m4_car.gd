extends RefCounted
## Playtest-only car finish. All overlays are local to the mobile Kaveri.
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

static func install(road: Node3D) -> void:
	if not road.android_drive or road.selected_vehicle != "kaveri":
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
		_rear_glass.albedo_color = Color("#18272dc9")
		_rear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rear_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_rear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_rear_glass.roughness = 0.23
		_rear_glass.metallic = 0.05
		_rear_glass.metallic_specular = 0.43
		_details = _rear_details()
		_lenses = _light_blades()
		_contact = _contact_plane()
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
	# Overall two opaque material overrides, one glazing override, two packed
	# finishing meshes and one alpha card. All existing cameras/wheels remain.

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
	# Opaque stamped nose of the undertray; three quiet longitudinal ribs.
	for x in [-.27,0.0,.27]:
		Bodywork._quad(st,Vector3(x-.012,.323,.908),Vector3(x+.012,.323,.908),
			Vector3(x+.009,.272,.877),Vector3(x-.009,.272,.877),shade,Vector3.BACK)
	st.index()
	return st.commit()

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
