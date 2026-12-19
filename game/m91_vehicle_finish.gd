extends RefCounted
## Original procedural automotive finishes. No textures, external resources,
## shader scripts, screen reads, extra lights, environment captures or next passes.
## Mat results are immutable and shared. Never animate a cached finish resource:
## switches must continue writing to each equipment lamp's OWN live material.

const IDS := [&"kaveri", &"nilgiri", &"satpura", &"konkan"]
const ROLES := [&"paint", &"roof", &"glass", &"glass_rear", &"rubber", &"trim",
	&"grille", &"alloy", &"brushed", &"tyre", &"brake_disc", &"dash",
	&"seat", &"stitch", &"accent", &"headlamp", &"tail", &"amber"]
# Preserve each M9 paint identity; trim colors are original material studies.
const PAINT := ["cb4c26","206764","74734f","80334d"]
const ROOF := ["bd4524","26373c","b6aa87","332b3b"]
const DASH := ["282b2b","2d373d","3e4039","322d35"]
const SEAT := ["454443","39464c","515047","473a45"]
const STITCH := ["98918a","859b99","b5ac89","ad9096"]
const ACCENT := ["b68457","be956e","a89c77","cca86b"]

static var _finishes := {}
static var _optics := {}

static func mat(role: StringName, vehicle_id: String = "kaveri") -> StandardMaterial3D:
	var i := IDS.find(StringName(vehicle_id))
	if i < 0:
		i = 0
	var k := role
	if role in [&"paint", &"roof", &"dash", &"seat", &"stitch", &"accent"]:
		k = StringName("%s/%s" % [IDS[i], role])
	if _finishes.has(k):
		return _finishes[k]
	var m := StandardMaterial3D.new()
	m.resource_name = "M91/%s" % k
	# Metallic bodies themselves are dielectric clear-coated paint, not mirrors.
	# Use the single standard specular lobe; Compatibility does not need a
	# layered clearcoat pass, screen-space reflections or high-end post FX.
	match role:
		&"paint": _pbr(m, PAINT[i], .22, .24, .62)
		&"roof": _pbr(m, ROOF[i], .14, .34, .54)
		&"dash": _pbr(m, DASH[i], .0, .86, .24)
		&"seat": _pbr(m, SEAT[i], .0, .94, .16)
		&"stitch": _pbr(m, STITCH[i], .0, .83, .20)
		&"accent": _pbr(m, ACCENT[i], .62, .37, .50)
		&"glass", &"glass_rear":
			# A single, two-sided laminated pane. No prism/refraction and no
			# depth prepass: those can darken the overlapping shell from inside.
			var rear := role == &"glass_rear"
			_pbr(m, "789098" if rear else "adc8c9", .0, .13, .45)
			m.albedo_color.a = .29 if rear else .135
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		&"rubber": _pbr(m, "232725", .0, .76, .24)
		&"trim": _pbr(m, "323736", .0, .56, .39)
		&"grille": _pbr(m, "151c1d", .14, .69, .32)
		&"alloy": _pbr(m, "bac2be", .78, .26, .5)
		&"brushed": _pbr(m, "87918f", .68, .43, .5)
		&"tyre": _pbr(m, "292b2b", .0, .95, .18)
		&"brake_disc": _pbr(m, "666f6f", .78, .50, .5)
		&"headlamp": _pbr(m, "bdc9c6", .34, .19, .57)
		&"tail": _pbr(m, "881c23", .04, .23, .56)
		&"amber": _pbr(m, "c87924", .05, .24, .54)
		_:
			# Debug signal for the author, but don't break a user's game.
			push_warning("Unknown M9.1 finish: %s" % role)
			_pbr(m, "535b59", .0, .63, .42)
	_finishes[k] = m
	return m

static func _pbr(m: StandardMaterial3D, hex: String, metal: float, rough: float, spec: float) -> void:
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = spec

# Called once after equipment is ready. Locate only the eight original lamp
# material identities. Do not replace the animated material reference, physics,
# transforms or real beam; static reflector surfaces have no light emission.
static func fit_optics(equipment: Node3D) -> int:
	if not is_instance_valid(equipment):
		return 0
	var lamps: Array = equipment.get("lamps")
	var signals: Array = equipment.get("indicators")
	var count := 0
	for child in equipment.get_children():
		var node := child as MeshInstance3D
		if not node or node.has_meta(&"m91_optics"):
			continue
		var box := node.mesh as BoxMesh
		if not box or not box.material:
			continue
		var live := box.material
		if not lamps.has(live) and not signals.has(live):
			continue
		var side := signf(node.position.x)
		var facing := signf(node.position.z)
		var width := box.size.x
		var key := "%d/%d/%d" % [roundi(width*1000.0), int(side), int(facing)]
		if not _optics.has(key):
			_optics[key] = _make_optic(width,side,facing)
		# The original per-lamp material keeps its light-switch colour and
		# unshaded mode. Baked neutral facet values modulate it, not the output state.
		(live as StandardMaterial3D).vertex_color_use_as_albedo = true
		node.mesh = _optics[key]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_surface_override_material(0,live)
		node.set_meta(&"m91_optics", true)
		count += 1
	return count

# Car front faces -Z. A shallow, chamfered reflector cup retains the original
# envelope at x/y and only projects 4mm past the stock box. Three sections
# (dark gasket, stamped reflector lip and faceted live lens) read at chase scale.
# All triangles use explicit outward normals and clockwise front-face winding.
static func _make_optic(width: float, side: float, facing: float) -> ArrayMesh:
	var half := width*.5
	var h := .0525
	var outline := PackedVector2Array([
		Vector2(-1,-.55),Vector2(-.86,-.94),Vector2(.71,-.94),
		Vector2(.97,-.51),Vector2(1,.50),Vector2(.86,.83),
		Vector2(.39,.95),Vector2(-.85,.94),Vector2(-1,.54)
	])
	var live := SurfaceTool.new()
	var bezel := SurfaceTool.new()
	var lip := SurfaceTool.new()
	for st: SurfaceTool in [live,bezel,lip]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	live.set_material(mat(&"headlamp"))
	bezel.set_material(mat(&"grille"))
	lip.set_material(mat(&"brushed"))
	var normal := Vector3(0,0,facing)
	var c := Vector3(-side*half*.09,.003,.025*facing)
	for i in outline.size():
		var j := (i+1)%outline.size()
		var a := Vector3(outline[i].x*half*side,outline[i].y*h,0)
		var b := Vector3(outline[j].x*half*side,outline[j].y*h,0)
		var ra := Vector3(a.x,a.y, .010*facing)
		var rb := Vector3(b.x,b.y, .010*facing)
		# Shallow twin terraces, then angled lens facets instead of a glowing box.
		var za := Vector3(a.x*.94,a.y*.88,.017*facing)
		var zb := Vector3(b.x*.94,b.y*.88,.017*facing)
		var ia := Vector3(a.x*.88,a.y*.74,.018*facing)
		var ib := Vector3(b.x*.88,b.y*.74,.018*facing)
		_face(bezel,a,ra,rb,(a+b)*.5)
		_face(bezel,a,rb,b,(a+b)*.5)
		_face(bezel,ra,za,zb,normal)
		_face(bezel,ra,zb,rb,normal)
		_face(lip,za,ia,ib,normal)
		_face(lip,za,ib,zb,normal)
		var facet: float = [.80,.74,.91,.76,.96,.87,1.0,.84,.95][i]
		live.set_color(Color(facet,facet,facet))
		_face(live,c,ia,ib,normal)
	var mesh := ArrayMesh.new()
	for st: SurfaceTool in [live,bezel,lip]:
		st.index()
		st.commit(mesh)
	mesh.resource_name = "M91/lamp_%.0f_%d_%d" % [width*1000, int(side), int(facing)]
	return mesh

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outside: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.dot(outside)<0.0:
		n = -n
		for v: Vector3 in [a,b,c]:
			st.set_normal(n)
			st.add_vertex(v)
	else:
		for v: Vector3 in [a,c,b]:
			st.set_normal(n)
			st.add_vertex(v)
