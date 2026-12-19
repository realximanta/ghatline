extends SceneTree
## Run this very same script on the pinned M9 commit and the draft revision.
## Only changes framing/overlays for photography; the car is the drivable scene.
const SIZE := Vector2i(1280,720)
const STATION := 176.0
const HOUR := 14.0
const FLEET := ["kaveri","nilgiri","satpura","konkan"]
const VIEWS := ["front-three-quarter","driver-eye"]
const FRONT_EYE := Vector3(3.80,1.70,-5.65)
const FRONT_AIM := Vector3(0.0,0.74,-1.08)

func _initialize() -> void:
	_run.call_deferred()

func _fail(msg: String) -> void:
	printerr("GHATLINE_M91_CAPTURE_FAILED: ",msg)
	quit(1)

func xyz(v: Vector3) -> Array:
	return [snappedf(v.x,0.00001),snappedf(v.y,0.00001),snappedf(v.z,0.00001)]

func pose(node: Node3D) -> Dictionary:
	var tr := node.global_transform
	return {"p":xyz(tr.origin),"x":xyz(tr.basis.x),"y":xyz(tr.basis.y),"z":xyz(tr.basis.z)}

func read_frame() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func remember_layers(node: Node, saved: Dictionary) -> void:
	if node is MeshInstance3D and node.is_visible_in_tree() and node.mesh != null:
		saved[node] = node.layers
	for c in node.get_children():
		remember_layers(c,saved)

func car_coverage(present: Image, absent: Image) -> float:
	# Require a material part of the actual candidate frame to be the car.
	# World and camera are frozen throughout, dynamic mirrors/UI are excluded.
	var diff := 0
	var n := 0
	for y in range(4,SIZE.y,8):
		for x in range(4,SIZE.x,8):
			var a := present.get_pixel(x,y)
			var b := absent.get_pixel(x,y)
			if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>0.04:
				diff += 1
			n += 1
	return float(diff)/float(n)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var validate := args.size()==1 and args[0]=="--validate-scenes-only"
	var out := OS.get_environment("GHATLINE_M91_CAPTURE_DIR")
	if not validate:
		if args.size()==1:
			out = args[0]
		if args.size()>1 or not out.is_absolute_path() or DisplayServer.get_name()=="headless":
			_fail("Use a graphical GL Compatibility display and an absolute output directory, or -- --validate-scenes-only for fixtures."); return
		if DirAccess.make_dir_recursive_absolute(out)!=OK:
			_fail("Could not create "+out); return
		if RenderingServer.get_current_rendering_method()!="gl_compatibility":
			_fail("This comparison requires the Compatibility renderer."); return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.size = SIZE
	var manifest := {"resolution":[SIZE.x,SIZE.y],"road_station_m":STATION,
		"hour":HOUR,"weather":"Clear","traffic":0,"hud":false,
		"note":"True driver eye with overlay hidden to expose physical geometry; not a framerate benchmark.",
		"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),
		"shots":[],"car_coverage":{}}
	for i in FLEET.size():
		var id := String(FLEET[i])
		var s = load("res://pass.tscn").instantiate()
		root.add_child(s)
		if not s.has_method("select_vehicle"):
			_fail("Playable scene did not load."); return
		s.set_process(false)
		s.set_physics_process(false)
		s.menu.vehicle_select.select(i)
		s.menu.vehicle_select.item_selected.emit(i)
		s.menu.launch.pressed.emit()
		s.set_traffic_density(0)
		s.place(STATION,false)
		s.weather.set_day_length(0.0)
		s.weather.set_hour(HOUR)
		s.weather.set_preset("Clear",true)
		s._refresh_climate()
		s.kit.set_quality(0)
		s._physics_process(1.0/60.0)
		s.body.reset_physics_interpolation()
		for n in s.get_children():
			if n is CanvasItem:
				n.hide()
		if s.sim.vehicle_id!=id or not s.driving or s.sim.running or absf(s.sim.speed)>0.1 or s.terrain.active.is_empty() or s.weather.preset!="Clear":
			_fail("Uninitialized shared capture fixture: "+id); return
		# Fixed metre offsets relative to the road, not fitted to candidate mesh bounds.
		var road := s.body.global_transform.orthonormalized() as Transform3D
		var outside := Camera3D.new()
		s.add_child(outside)
		outside.fov=49.0
		outside.near=0.06
		outside.far=420.0
		outside.look_at_from_position(road*FRONT_EYE,road*FRONT_AIM,road.basis.y)
		outside.reset_physics_interpolation()
		for view: String in VIEWS:
			var lens: Camera3D = outside
			if view=="driver-eye":
				s.handle(KEY_C)
				lens=s.camera
				if not s.cockpit or s.walker.on_foot:
					_fail("C did not enter actual cockpit: "+id); return
			lens.make_current()
			lens.reset_physics_interpolation()
			await process_frame
			await process_frame
			if root.get_camera_3d()!=lens:
				_fail("Expected camera not active: "+id+" "+view); return
			var name := id+"-"+view+".png"
			var anchors := []
			for j in 4:
				anchors.append(xyz(s.wheels[j].global_position))
			manifest.shots.append({"file":name,"vehicle":id,"view":view,"camera":pose(lens),
				"fov":lens.fov,"near":lens.near,"far":lens.far,"wheels":anchors,"car_pose":pose(s.body)})
			if validate:
				continue
			var frame := await read_frame()
			var layer_masks := {}
			remember_layers(s.body,layer_masks)
			for m in layer_masks:
				m.layers=0
			var no_car := await read_frame()
			for m in layer_masks:
				m.layers=layer_masks[m]
			if frame==null or no_car==null or frame.get_size()!=SIZE or no_car.get_size()!=SIZE:
				_fail("Missing native 720p readback: "+name); return
			var coverage := car_coverage(frame,no_car)
			if coverage<0.045 or coverage>0.94:
				_fail("%s: car did not occupy a usable portion of the frame (%.3f)"%[name,coverage]); return
			manifest.car_coverage[name]=coverage
			if frame.save_png(out.path_join(name))!=OK:
				_fail("Couldn't save "+name); return
			print("GHATLINE_M91_FRAME ",name," car=",snappedf(coverage,0.001))
		s.free()
		await process_frame
	var metadata := out.path_join("capture.json") if not validate else OS.get_environment("GHATLINE_M91_FIXTURE_MANIFEST")
	if not metadata.is_empty():
		var f := FileAccess.open(metadata,FileAccess.WRITE)
		if f==null:
			_fail("Could not write capture manifest"); return
		f.store_string(JSON.stringify(manifest,"\t")+"\n")
		f.close()
	print(("GHATLINE_M91_SHOTS_VALID " if validate else "GHATLINE_M91_CAPTURE_OK ")+str(manifest.shots.size()))
	quit(0)
