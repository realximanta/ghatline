extends SceneTree
const Cabin := preload("res://m91_cockpit.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func blocked(faces: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for j in range(0,faces.size(),3):
		var hit = Geometry3D.segment_intersects_triangle(a,b,faces[j],faces[j+1],faces[j+2])
		if hit != null: return true
	return false

func _initialize() -> void:
	var seen_colors := {}
	var seen_geometry := {}
	for id in ["kaveri","nilgiri","satpura","konkan"]:
		var cab := Cabin.build(id)
		var other := Cabin.build(id)
		var fixed := cab.get_node("CabinFittings") as MeshInstance3D
		check(fixed.mesh == other.get_node("CabinFittings").mesh, id+" cached immutable trim")
		check(fixed.mesh.get_surface_count()==6 and cab.get_child_count()==3, id+" budget: six fixed material surfaces and two moving needles")
		var faces := fixed.mesh.get_faces()
		var count := faces.size()/3
		print(id," cockpit triangles=",count)
		check(count>600 and count<5700,id+" bounded detail")
		var digest := hash(faces)
		check(not seen_geometry.has(digest),id+" identifiable relief")
		seen_geometry[digest]=true
		var seat_colour: Color=fixed.mesh.surface_get_material(1).albedo_color
		check(not seen_colors.has(seat_colour),id+" distinct upholstery")
		seen_colors[seat_colour]=true
		var p := Vector3(0.34,1.21,-1.51)
		# Driver and seated passenger use M8's actual origins; verify an open
		# road sightline throughout the existing adjustable seat-height range.
		for offset in [-0.07,0.0,0.09]:
			var eye := p+Vector3(0,offset,0)
			for yaw in [-0.30,0.0,0.30]:
				var to := eye+Vector3(yaw,-0.06,-1.0)*3.1
				check(not blocked(faces,eye,to),id+" unblocked winding-road sightline")
		for dial in [cab.get_child(1),cab.get_child(2)]:
			var toward: Vector3=dial.position
			check(not blocked(faces,p,toward+Vector3(0.023,0.0,0.003)),id+" gauge face visible to driver")
		check(not blocked(faces,Vector3(-0.36,0.70,-1.19),Vector3(-0.36,1.20,-1.19)),id+" passenger torso and face space")
		var speed := cab.get_node("SpeedNeedle") as MeshInstance3D
		var tach := cab.get_node("TachNeedle") as MeshInstance3D
		var old_speed := speed.basis
		var old_tach := tach.basis
		Cabin.update_instruments(cab,25.0,0,6000)
		check(not speed.basis.is_equal_approx(old_speed) and tach.basis.is_equal_approx(old_tach),id+" speed changes independently")
		var half_speed := speed.basis
		Cabin.update_instruments(cab,-25.0,3000.0,6000)
		check(speed.basis.is_equal_approx(half_speed) and speed.basis.is_equal_approx(tach.basis),id+" reverse magnitude and scaled tach")
		Cabin.update_instruments(cab,10000.0,25000.0,6000)
		var capped := tach.basis
		Cabin.update_instruments(cab,50.0,6000.0,6000)
		check(speed.basis.is_equal_approx(capped) and tach.basis.is_equal_approx(capped),id+" capped travel")
		check(other.get_child(1).basis.is_equal_approx(old_speed),id+" independent live hand instances")
		other.free()
		cab.free()
	print("M91_COCKPIT ",checks," checks; ",failures," failures")
	quit(1 if failures else 0)
