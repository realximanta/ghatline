extends RefCounted

## GHATLINE original: a spruce crown built from folded, drooping boughs.
## One opaque surface for the whole crown; no alpha cards, textures, extra
## instances or per-frame animation. Y is 0..1; radial extent is about 1.
## The owning stream supplies its own material and per-tree MultiMesh tint.

static var _crown: ArrayMesh

static func crown_mesh() -> ArrayMesh:
	if _crown != null:
		return _crown
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each whorl is independently staggered and narrows toward the leader.
	# Columns: branch count, tip height, radius, hub height, phase (radians).
	for whorl in [
		[8, 0.040, 1.00, 0.37, 0.05],
		[7, 0.223, 0.84, 0.55, 0.48],
		[6, 0.414, 0.66, 0.74, 1.03],
		[5, 0.610, 0.46, 0.87, 1.89],
		[4, 0.791, 0.24, 1.00, 0.38],
	]:
		var count := int(whorl[0])
		var y := float(whorl[1])
		var r := float(whorl[2])
		var hub_y := float(whorl[3])
		var phase := float(whorl[4])
		var step := TAU / count
		var hub := Vector3(0.05 * sin(phase), hub_y, 0.04 * cos(phase))
		for i in count:
			var angle := phase + step * i
			var wobble := sin(i * 2.41 + phase * 3.0)
			var reach := r * (0.90 + 0.10 * wobble)
			var bend := angle + 0.09 * sin(i * 1.83 + phase)
			var dy := hub_y - y
			var tip := _polar(bend, reach, y + 0.026 * wobble)
			var left := _polar(angle - step * 0.54, reach * 0.63, y + dy * 0.28)
			var right := _polar(angle + step * 0.55, reach * 0.65, y + dy * 0.31)
			var ridge := _polar(bend, reach * 0.55, y + dy * 0.55)
			var shade := 0.81 + 0.10 * wobble + 0.09 * y
			var inner := Color(0.66, 0.71, 0.69) * shade
			var edge := Color(0.83, 0.91, 0.86) * shade
			var sun := Color(0.94, 1.0, 0.94) * shade
			_triangle(st, hub, left, ridge, inner, edge, sun)
			_triangle(st, left, tip, ridge, edge, sun, sun)
			_triangle(st, hub, ridge, right, inner, sun, edge)
			_triangle(st, ridge, tip, right, sun, sun, edge)
	_crown = st.commit()
	_crown.resource_name = "Val Sera spruce / 120 triangles"
	return _crown

static func _polar(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	# Clockwise front faces in Godot; use the upward-facing side of the bough.
	var cross_product := (b - a).cross(c - a)
	var up := cross_product.y > 0.0
	var n := cross_product.normalized() if up else -cross_product.normalized()
	_vertex(st, a, n, ca)
	_vertex(st, c if up else b, n, cc if up else cb)
	_vertex(st, b if up else c, n, cb if up else cc)

static func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, tint: Color) -> void:
	st.set_normal(n)
	st.set_color(Color(tint.r, tint.g, tint.b, 1.0))
	st.add_vertex(p)
