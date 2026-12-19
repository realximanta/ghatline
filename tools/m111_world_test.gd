extends SceneTree
## Identical guard on the M11 baseline and M11.1 candidate. The signature
## hashes collidable items and physical road samples only, not visual scenery.
const A = preload("res://alps.gd")
const Cell = preload("res://cell.gd")
const REGIONS := ["val_sera","lago_bruma","col_vetro"]
const WINDOW := 8

func _initialize() -> void:
	for region: String in REGIONS:
		if not A.set_region(region):
			push_error("Missing region: "+region)
			quit(1)
			return
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		var payload := PackedInt32Array()
		for i in A.COUNT:
			var cell := Cell.new()
			cell.build(i)
			if cell.verts.size() != cell.normals.size() or cell.verts.size() != cell.colors.size() or cell.verts.size() != cell.material_kinds.size():
				push_error("Bad streamed vertex array at %s/%d"%[region,i])
				quit(1)
				return
			for item in cell.solids:
				var p:Vector3 = item[0]
				hash.update(("%d/%d/%d/%d/%d;"%[i,roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000),roundi(float(item[1])*1000)]).to_utf8_buffer())
			for j in range(0,200,10):
				var s := float(i*200+j)
				var p := A.point(s)
				hash.update(("%d/%d/%d/%d/%d/%d/%s/%s;"%[i,j,roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000),roundi(A.spur(s)*1000),A.tunnel(s),A.bridge(s)]).to_utf8_buffer())
			# Same conservative proxy used by M11 stream test (not RAM/VRAM).
			payload.append(cell.verts.size()*48+cell.boxes.size()*64+cell.pines.size()*64)
		var peak := 0
		for i in A.COUNT:
			var bytes := 0
			for j in WINDOW: bytes += payload[posmod(i+j,A.COUNT)]
			peak = maxi(peak,bytes)
		print("GHATLINE_M111_WORLD_SIGNATURE ",region," ",hash.finish().hex_encode())
		print("GHATLINE_M111_GEOMETRY_PAYLOAD ",region," ",peak)
	A.set_region("val_sera")
	print("GHATLINE_M111_WORLD_PASS")
	quit()
