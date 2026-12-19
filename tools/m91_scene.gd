extends SceneTree
## Rendering asset acceptance on the real game scene. Budgets count every
## visible instance, not just unique cached assets. No frame-time claim.
const Fleet:=preload("res://m9_vehicles.gd")
const DT:=1.0/60.0
const MAX_TRIS:=40000
const MAX_SURFACES:=135
const MAX_VISIBLE_MESHES:=75
var checks:=0
var failures:=0

func _initialize()->void:
	_run.call_deferred()

func check(ok:bool,msg:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error("M9.1 scene: "+msg)
	return ok

func part_counts(node:Node)->Vector3i:
	var total:=Vector3i.ZERO # visible instances, surfaces, triangles
	if node is MeshInstance3D and node.is_visible_in_tree() and node.layers!=0 and node.mesh!=null:
		total=Vector3i(1,node.mesh.get_surface_count(),floori(node.mesh.get_faces().size()/3.0))
	for c in node.get_children():
		total+=part_counts(c)
	return total

func visible_bounds(node:Node,frame:Transform3D,pieces:Array[AABB])->void:
	if node is MeshInstance3D and node.is_visible_in_tree() and node.layers!=0 and node.mesh!=null:
		pieces.append((frame*node.global_transform)*node.get_aabb())
	for c in node.get_children():
		visible_bounds(c,frame,pieces)

func tick(s,frames:int)->void:
	for i in frames:
		s._physics_process(DT)
		s._process(DT)

func tap(s,key:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	e.physical_keycode=key
	s._unhandled_key_input(e)

func key_state(key:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.physical_keycode=key
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _run()->void:
	var s=load("res://pass.tscn").instantiate()
	root.add_child(s)
	s.set_process(false); s.set_physics_process(false)
	var wheel_ids:=[]
	var totals:={}
	for j in 4:
		wheel_ids.append(s.wheels[j].get_instance_id())
	for id: String in ["kaveri","nilgiri","satpura","konkan","kaveri"]:
		var prof:=Fleet.profile(id)
		var index:=Fleet.IDS.find(id)
		s.menu.vehicle_select.select(index)
		s.menu.vehicle_select.item_selected.emit(index)
		check(s.selected_vehicle==id and s.sim.vehicle_id==id,id+": chooser drives both visuals and simulation")
		var exterior:Node3D=s.body.get_node_or_null("M91Exterior")
		var cabin:Node3D=s.body.get_node_or_null("M91Cockpit")
		var skin:Node3D=s.door.get_node_or_null("M91DoorSkin")
		if not check(exterior!=null and cabin!=null and skin!=null,id+": original body, cockpit, and moving door meshes present"):
			break
		check(not s.sim.running and s.cluster.sim==s.sim and s.menu.visible,id+": engine off and cluster linked to actual simulation")
		s.menu.launch.pressed.emit()
		s.set_traffic_density(0)
		s.place(176.0)
		tick(s,1)
		check(s.body.find_children("M91Exterior","Node3D",true,false).size()==1 and s.body.find_children("M91Cockpit","Node3D",true,false).size()==1,id+": no old identity retained after selection")
		var solid_counts:=part_counts(exterior); var cabin_counts:=part_counts(cabin)
		check(solid_counts.z>160 and cabin_counts.z>160 and part_counts(skin).z>8,id+": exterior, moving door, and fitted cabin contain visible modelled surfaces")
		check(part_counts(s.glass).z>0 and s.glass.get_parent()==s.door,id+": real visible pane remains on original opening door")
		var counts:=part_counts(s.body)
		check(counts.x<=MAX_VISIBLE_MESHES and counts.y<=MAX_SURFACES and counts.z<=MAX_TRIS,id+": visible vehicle below the static geometry/draw budget")
		if totals.has(id):
			check(totals[id]==counts,id+": repeated selection does not accumulate vehicle geometry")
		totals[id]=counts
		var bounds_list:Array[AABB]=[]
		visible_bounds(exterior,s.body.global_transform.affine_inverse(),bounds_list)
		if not check(not bounds_list.is_empty(),id+": visible exterior geometry can be measured"): break
		var bounds:AABB=bounds_list[0]
		for b in bounds_list:
			bounds=bounds.merge(b)
		var dims:Vector3=bounds.size*s.body.scale
		check(absf(dims.x-float(prof.width))<0.34 and absf(dims.z-float(prof.length))<0.39 and absf(dims.y-float(prof.body_height))<0.53,id+": visible body stays inside the physical vehicle envelope")
		var anchors_ok:=true
		for i in 4:
			var mount:MeshInstance3D=s.wheels[i]
			anchors_ok=anchors_ok and mount.get_instance_id()==wheel_ids[i] and mount.is_visible_in_tree() and mount.layers!=0 and mount.mesh is ArrayMesh
			if mount.mesh!=null:
				var tire_box:AABB=mount.get_aabb()
				var b:Basis=mount.global_transform.basis
				anchors_ok=anchors_ok and absf(tire_box.size.x*b.x.length()*0.5-float(prof.radius))<0.004 and absf(tire_box.size.z*b.z.length()*0.5-float(prof.radius))<0.004
		check(anchors_ok,id+": four original unsquashed animated wheel mounts match the simulation radii")
		var tr:float=s.wheels[0].global_position.distance_to(s.wheels[1].global_position)
		var wb:float=s.wheels[0].global_position.distance_to(s.wheels[2].global_position)
		check(absf(tr-float(prof.track))<0.02 and absf(wb-float(prof.wheelbase))<0.02,id+": original axle spacing and track")
		check(s.door.position.is_equal_approx(Vector3(0.78,0,-1.98)) and s.glass.position.is_equal_approx(Vector3(-0.025,1.13,0.65)),id+": canonical hinge and closed-glass resting coordinates")
		tap(s,KEY_C); tick(s,1)
		check(s.cockpit and s.camera.current and root.get_camera_3d()==s.camera and s.cluster.visible and is_equal_approx(s.camera.fov,68),id+": real cockpit view and live instrument overlay")
		var hands:=[cabin.get_node_or_null("SpeedNeedle"),cabin.get_node_or_null("TachNeedle")]
		if check(hands[0]!=null and hands[1]!=null,id+": physical speed and tach needles installed"):
			var cold:float=hands[1].rotation.z
			var still:float=hands[0].rotation.z
			tap(s,KEY_I); tick(s,95)
			check(s.sim.running and absf(angle_difference(cold,hands[1].rotation.z))>0.1,id+": physical tach follows real ignition")
			tap(s,KEY_1); key_state(KEY_W,true); tick(s,90); key_state(KEY_W,false)
			check(s.sim.speed>0.5 and absf(angle_difference(still,hands[0].rotation.z))>0.04,id+": physical speed needle follows real first-gear motion")
			tap(s,KEY_K)
		# Recovery clears residual wheel slip/oscillation from the acceleration test.
		# Park at the level start, shut off and hold both brakes through the door cycle.
		tap(s,KEY_R); tap(s,KEY_K); s.place(0.0); key_state(KEY_H,true); key_state(KEY_S,true); s.sim.speed=0; s.sim.lateral=0; s.sim.yaw_rate=0; s.sim.omega.fill(0)
		tap(s,KEY_O); tap(s,KEY_U); tick(s,70)
		check(s.door.rotation.y>1 and s.glass.position.y<0.64 and skin.get_parent()==s.door,id+": door skin opens and visible glass drops")
		tap(s,KEY_O); tap(s,KEY_U); tick(s,70)
		check(s.door.rotation.y<0.02 and s.glass.position.y>1.12,id+": door and glass close again before swapping")
		key_state(KEY_H,false); key_state(KEY_S,false)
		tap(s,KEY_L); tap(s,KEY_L); tick(s,1)
		check(s.kit.lights==2 and s.kit.beam.visible,id+": original high beam still activates")
		# Restore controls to neutral for the next identity (Pause does not reset them).
		tap(s,KEY_L); tap(s,KEY_C); tap(s,KEY_C); tap(s,KEY_ESCAPE)
		s.sim.speed=0; s.sim.lateral=0; s.sim.yaw_rate=0; s.sim.omega.fill(0)
		print("M9.1 mesh budget ",id," visible=",counts.x," surfaces=",counts.y," tris=",counts.z," envelope=",dims)
	if failures==0:
		check(totals.size()==4,"all four player vehicles exercised")
	s.free()
	print("M9.1 integrated: ",checks-failures,"/",checks," checks")
	print("GHATLINE_M91_SCENE_PASS" if failures==0 else "GHATLINE_M91_SCENE_FAILED")
	quit(0 if failures==0 else 1)
