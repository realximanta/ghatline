extends SceneTree
## Visual-only guard: use the same script on M6 and M6.1. The printed signature
## represents ordered obstacle footprints, not rendering buffers.
const Cell = preload("res://cell.gd")
const Alps = preload("res://alps.gd")

func _initialize() -> void:
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	var stats := {}
	var candidate := false
	for id in Alps.COUNT:
		var cell := Cell.new()
		cell.build(id)
		for item in cell.solids:
			var p: Vector3 = item[0]
			hash_ctx.update(("%d:%d,%d,%d:%d;" % [id, roundi(p.x * 1000.0),
				roundi(p.y * 1000.0), roundi(p.z * 1000.0), roundi(item[1] * 1000.0)]).to_utf8_buffer())
		if "material_kinds" not in cell:
			continue
		candidate = true
		var kinds: PackedVector2Array = cell.material_kinds
		if kinds.size() != cell.verts.size() or kinds.size() % 3 != 0:
			push_error("M6.1 surface-kind attributes disagree with geometry in cell %d" % id)
			quit(1)
			return
		for i in range(0, kinds.size(), 3):
			var k := kinds[i].x
			if k != kinds[i+1].x or k != kinds[i+2].x or k < 0.0 or k > 8.0 or floorf(k) != k:
				push_error("M6.1 blended or invalid material kind in cell %d" % id)
				quit(1)
				return
			stats[int(k)] = int(stats.get(int(k),0))+1
	if candidate and stats.size() != 9:
		push_error("M6.1 expected all nine material kinds, got %s" % [stats.keys()])
		quit(1)
		return
	print("GHATLINE_OBSTACLE_FOOTPRINTS " + hash_ctx.finish().hex_encode())
	print("GHATLINE_M61_GEOMETRY_PASS")
	quit(0)
