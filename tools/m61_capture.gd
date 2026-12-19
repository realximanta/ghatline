extends SceneTree
## Compare the exact same four views of the real Val Sera scene across revisions.
## godot --path game --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy \
##   --script /absolute/path/to/m61_capture.gd -- /absolute/output/directory
## --headless ... -- --validate-scenes-only checks setup, never writes images.
const ROAD = preload("res://alps.gd")
const SIZE := Vector2i(1280,720)
# [filename, road station, gravel branch, eye offset/height, aim advance/offset/height, hour]
# Camera positions are relative to the pre-M6.1 road, not to decorative meshes.
const SHOTS := [
	["village", 89.0, false, -1.55, 2.15, 41.0, 3.0, 1.65, 14.0],
	["viaduct", 992.0, false, 1.6, 2.35, 47.0, -3.5, 1.80, 14.0],
	["gravel", 3000.0, true, -0.7, 2.05, 34.0, -0.4, 1.6, 16.0],
	["summit", 4890.0, false, -2.0, 2.65, 53.0, 4.0, 2.70, 9.0],
]

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	printerr("GHATLINE_M61_CAPTURE_FAILED: ",reason)
	quit(1)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var validate := args.size()==1 and args[0]=="--validate-scenes-only"
	if not validate and (args.size()!=1 or not args[0].is_absolute_path()):
		_fail("Pass an absolute output directory after --"); return
	if not validate and DisplayServer.get_name()=="headless":
		_fail("A real display/OpenGL framebuffer is required; use Xvfb + Mesa for CI."); return
	var folder := "" if validate else args[0]
	if not validate and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		_fail("Cannot create output directory: "+folder); return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.size = SIZE
	var scene = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.menu.hide()
	scene.nav.hide()
	scene.hud.hide()
	scene.cluster.hide()
	scene.road_hud.hide()
	scene.set_traffic_density(0)
	# Isolate scenery. No moving car, camera smoothing, precipitation, or UI text.
	scene.body.hide()
	var lens := Camera3D.new()
	scene.add_child(lens)
	lens.fov = 62.0
	lens.near = 0.12
	lens.far = 420.0
	lens.make_current()
	var manifest := {"map":"Val Sera","method":RenderingServer.get_current_rendering_method(),
		"adapter":RenderingServer.get_video_adapter_name(),"size":[SIZE.x,SIZE.y],"fov":lens.fov,
		"far":lens.far,"traffic":0,"weather":"Clear","shots":[]}
	for shot: Array in SHOTS:
		var station := float(shot[1])
		var branch := bool(shot[2])
		var ahead := station+float(shot[5])
		var origin := ROAD.point(station,float(shot[3])+(ROAD.spur(station) if branch else 0.0),float(shot[4]))
		var aim := ROAD.point(ahead,float(shot[6])+(ROAD.spur(ahead) if branch else 0.0),float(shot[7]))
		scene.place(station,branch) # real synchronous streaming path (also retires prior cells)
		scene.weather.set_day_length(0.0)
		scene.weather.set_hour(float(shot[8]))
		scene.weather.set_preset("Clear",true)
		scene._refresh_climate()
		lens.look_at_from_position(origin,aim,Vector3.UP)
		lens.reset_physics_interpolation()
		# A frame to release stale queued chunks; settle transforms before readback.
		await process_frame
		await process_frame
		if not lens.current or scene.terrain.active.is_empty() or scene.weather.preset!="Clear":
			_fail("Uninitialized capture scene: "+str(shot[0])); return
		var filename := str(shot[0])+".png"
		manifest.shots.append({"file":filename,"station":station,"branch":branch,"hour":shot[8],
			"eye":[origin.x,origin.y,origin.z],"target":[aim.x,aim.y,aim.z]})
		if validate:
			continue
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame==null or frame.is_empty() or frame.get_size()!=SIZE:
			_fail("Missing 1280x720 root framebuffer: "+filename); return
		# Reject uniform frames; never save a black/error screenshot as evidence.
		var low := 1.0
		var high := 0.0
		for y in range(9,SIZE.y,50):
			for x in range(9,SIZE.x,50):
				var l := frame.get_pixel(x,y).get_luminance()
				low=minf(low,l)
				high=maxf(high,l)
		if high-low<0.045 or frame.save_png(folder.path_join(filename))!=OK:
			_fail("Uniform or unwritable image: "+filename); return
		print("GHATLINE_M61_FRAME ",filename)
	if validate:
		print("GHATLINE_M61_SHOTS_VALID ",SHOTS.size())
	else:
		var file := FileAccess.open(folder.path_join("capture.json"),FileAccess.WRITE)
		if file==null:
			_fail("Could not write capture manifest"); return
		file.store_string(JSON.stringify(manifest,"\t")+"\n")
		file.close()
		print("GHATLINE_M61_CAPTURE_OK ",SHOTS.size())
	quit(0)
