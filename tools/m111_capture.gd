extends SceneTree
## Six matched M11/M11.1 environmental frames from the actual streamed driving scene.
## --script tools/m111_capture.gd -- /absolute/output; -- --validate-scenes-only
## on a headless machine checks setup only and will never create pretend images.
const A = preload("res://alps.gd")
const SIZE := Vector2i(1280,720)
# File stem, region, station, gravel, eye lateral/height, aim advance/lateral/height.
# Follow the two expansion regions in both directions plus a Val Sera control.
# Hour and preset are fixed independently so neither capture depends on wall time.
const SHOTS := [
	["val-sera-hamlet-day","val_sera",89.0,false,-1.55,2.15,41.0,3.0,1.65,14.0,"Clear"],
	["lago-bruma-dam-day","lago_bruma",1204.0,false,3.5,5.2,62.0,-46.0,-5.2,14.0,"Clear"],
	["lago-bruma-hamlet-rain","lago_bruma",109.0,false,3.0,3.4,51.0,-40.0,9.0,12.5,"Rain"],
	["lago-bruma-shore-dusk","lago_bruma",1254.0,false,2.0,4.35,56.0,-68.0,-4.6,17.65,"Clear"],
	["col-vetro-ridge-day","col_vetro",3402.0,true,0.9,2.75,60.0,-2.0,2.6,14.0,"Clear"],
	["col-vetro-lookout-snow","col_vetro",8513.0,true,-1.7,2.3,32.0,12.7,1.5,15.5,"Snow"],
]

func _initialize() -> void:
	run.call_deferred()

func fail(why:String)->void:
	printerr("GHATLINE_M111_CAPTURE_FAILED: ",why)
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
		"dimensions":[SIZE.x,SIZE.y],"traffic":0,"hud":false,"fov":camera.fov,"near":camera.near,"far":camera.far,"readme":"Fixed regional views of the running game. Not a hardware performance test.","shots":[]}
	for row:Array in SHOTS:
		var region:=str(row[1])
		if not scene.select_region(region) or A.region_id!=region:
			fail("Could not select "+region+" from parked Free Roam."); return
		var s:=float(row[2]); var b:=bool(row[3]); var t:=s+float(row[6])
		scene.place(s,b)
		scene.set_traffic_density(0)
		scene.weather.set_day_length(0.0)
		scene.weather.set_hour(float(row[9]))
		scene.weather.set_preset(str(row[10]),true)
		scene._refresh_climate()
		for child in scene.get_children():
			if child is CanvasItem: child.hide()
		scene.body.hide()
		var eye:=A.point(s,float(row[4])+(A.spur(s) if b else 0.0),float(row[5]))
		var aim:=A.point(t,float(row[7])+(A.spur(t) if b else 0.0),float(row[8]))
		camera.look_at_from_position(eye,aim,Vector3.UP)
		camera.make_current()
		camera.reset_physics_interpolation()
		# A stopped inspection has no random tick count. Drive the real seeded
		# precipitation once at the inspection camera with a fixed animation phase.
		scene.precipitation.set_enabled(true)
		scene.precipitation.elapsed = 0.0
		scene.precipitation.update_weather(0.0,camera,scene.weather.rain,scene.weather.snow,true)
		await process_frame
		await process_frame
		if root.get_camera_3d()!=camera or not scene.terrain.active.has(floori(s/A.CELL)) or scene.weather.preset!=str(row[10]) or (b and A.spur(s)<6):
			fail("Wrong camera, weather, road or region at "+str(row[0])); return
		if scene.precipitation.rain_batch.multimesh.visible_instance_count!=roundi(scene.precipitation.RAIN_CAP*scene.weather.rain) or scene.precipitation.snow_batch.multimesh.visible_instance_count!=roundi(scene.precipitation.SNOW_CAP*scene.weather.snow):
			fail("Precipitation count does not match weather for "+str(row[0])); return
		var file:=str(row[0])+".png"
		manifest.shots.append({"file":file,"region":region,"station":s,"gravel":b,"eye":xyz(eye),"aim":xyz(aim),
			"hour":scene.weather.hour,"weather":scene.weather.preset,"visibility_m":scene.weather.visibility_m,
			"rain_instances":scene.precipitation.rain_batch.multimesh.visible_instance_count,
			"snow_instances":scene.precipitation.snow_batch.multimesh.visible_instance_count})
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
		print("GHATLINE_M111_FRAME ",file)
	if not validate:
		var f:=FileAccess.open(dest.path_join("capture.json"),FileAccess.WRITE)
		if f==null: fail("Could not save capture.json"); return
		f.store_string(JSON.stringify(manifest,"\t")+"\n")
		f.close()
	scene.free()
	print(("GHATLINE_M111_SHOTS_VALID " if validate else "GHATLINE_M111_CAPTURE_OK ")+str(SHOTS.size()))
	quit(0)
