extends SceneTree
## Four real M11 scenery/facility frames, NOT an M11.1 comparison or FPS test.
## --script tools/m11_capture.gd -- /absolute/output; -- --validate-scenes-only
## on a headless machine checks setup only and will never create pretend images.
const A = preload("res://alps.gd")
const SIZE := Vector2i(1280,720)
# File stem, region, station, gravel, eye lateral/height, aim advance/lateral/height.
const SHOTS := [
	["lago-bruma-dam","lago_bruma",1204.0,false,3.5,5.2,62.0,-46.0,-5.2],
	["lago-bruma-petrol","lago_bruma",731.0,false,-2.0,2.0,31.0,14.0,2.0],
	["col-vetro-ridge","col_vetro",3402.0,true,0.9,2.75,60.0,-2.0,2.6],
	["col-vetro-lookout","col_vetro",8513.0,true,-1.7,2.3,32.0,12.7,1.5],
]

func _initialize() -> void:
	run.call_deferred()

func fail(why:String)->void:
	printerr("GHATLINE_M11_CAPTURE_FAILED: ",why)
	quit(1)

func xyz(pos:Vector3)->Array:
	return [pos.x,pos.y,pos.z]

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var validate:=args.size()==1 and args[0]=="--validate-scenes-only"
	var dest:="" if validate or args.is_empty() else args[0]
	if not validate and (args.size()!=1 or not dest.is_absolute_path() or DisplayServer.get_name()=="headless"):
		fail("Graphical GL Compatibility display and one absolute output folder required."); return
	if not validate and (RenderingServer.get_current_rendering_method()!="gl_compatibility" or DirAccess.make_dir_recursive_absolute(dest)!=OK):
		fail("Make output directory available and use --rendering-method gl_compatibility."); return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor=1.0
	root.size=SIZE
	var scene=load("res://pass.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	var camera:=Camera3D.new()
	scene.add_child(camera)
	camera.fov=65.0
	camera.near=0.12
	camera.far=520.0
	var manifest:={"method":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),
		"dimensions":[SIZE.x,SIZE.y],"hour":14,"weather":"Clear","fov":camera.fov,"readme":"M11 regional previews, not hardware benchmarks or M11.1 graphics comparisons.","shots":[]}
	for row:Array in SHOTS:
		var region:=str(row[1])
		if not scene.select_region(region) or A.region_id!=region:
			fail("Could not select "+region+" from parked Free Roam."); return
		var s:=float(row[2]); var b:=bool(row[3]); var t:=s+float(row[6])
		scene.place(s,b)
		scene.set_traffic_density(0)
		scene.weather.set_day_length(0.0)
		scene.weather.set_hour(14.0)
		scene.weather.set_preset("Clear",true)
		scene._refresh_climate()
		for child in scene.get_children():
			if child is CanvasItem: child.hide()
		scene.body.hide()
		var eye:=A.point(s,float(row[4])+(A.spur(s) if b else 0.0),float(row[5]))
		var aim:=A.point(t,float(row[7])+(A.spur(t) if b else 0.0),float(row[8]))
		camera.look_at_from_position(eye,aim,Vector3.UP)
		camera.make_current()
		camera.reset_physics_interpolation()
		await process_frame
		await process_frame
		if root.get_camera_3d()!=camera or not scene.terrain.active.has(floori(s/A.CELL)) or scene.weather.preset!="Clear" or (b and A.spur(s)<6):
			fail("Wrong camera, weather, road or region at "+str(row[0])); return
		var file:=str(row[0])+".png"
		manifest.shots.append({"file":file,"region":region,"station":s,"gravel":b,"eye":xyz(eye),"aim":xyz(aim)})
		if validate: continue
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		if frame==null or frame.is_empty() or frame.get_size()!=SIZE:
			fail("No full 720p framebuffer for "+file); return
		var low:=1.0; var high:=0.0
		for y in range(21,SIZE.y,40):
			for x in range(11,SIZE.x,40):
				var v:=frame.get_pixel(x,y).get_luminance()
				low=minf(low,v); high=maxf(high,v)
		if high-low<0.05 or frame.save_png(dest.path_join(file))!=OK:
			fail("Uniform/unwritable frame "+file); return
		print("GHATLINE_M11_FRAME ",file)
	if not validate:
		var f:=FileAccess.open(dest.path_join("capture.json"),FileAccess.WRITE)
		if f==null: fail("Could not save capture.json"); return
		f.store_string(JSON.stringify(manifest,"\t")+"\n")
		f.close()
	scene.free()
	print(("GHATLINE_M11_SHOTS_VALID " if validate else "GHATLINE_M11_CAPTURE_OK ")+str(SHOTS.size()))
	quit(0)
