extends SceneTree
## Sample matched framebuffer pixels; do not treat PNG metadata as a visual change.
const SIZE := Vector2i(1280,720)
const NAMES := ["val-sera-hamlet-day","lago-bruma-dam-day","lago-bruma-hamlet-rain","lago-bruma-shore-dusk","col-vetro-ridge-day","col-vetro-lookout-snow"]
func die(message:String)->void:
	printerr("GHATLINE_M111_PAIRS_FAILED: ",message)
	quit(1)
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		die("Expected the before/after output directory"); return
	var folder:=args[0]
	var metrics:={}
	var sheet:=Image.create_empty(1280,360*NAMES.size(),false,Image.FORMAT_RGB8)
	for i in NAMES.size():
		var name:=String(NAMES[i])+".png"
		var baseline:=Image.load_from_file(folder.path_join("before").path_join(name))
		var candidate:=Image.load_from_file(folder.path_join("after").path_join(name))
		if baseline==null or candidate==null or baseline.get_size()!=SIZE or candidate.get_size()!=SIZE:
			die("Missing/wrong-size frames: "+name); return
		var changed:=0
		var road_changed:=0
		var samples:=0
		var road_samples:=0
		var rgb_luma_bins:=[{},{}]
		for y in range(2,SIZE.y,4):
			for x in range(2,SIZE.x,4):
				var a:=baseline.get_pixel(x,y)
				var b:=candidate.get_pixel(x,y)
				var differs:=maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>4.0/255.0
				changed+=int(differs)
				samples+=1
				# Avoid credit for changing just a sky gradient or an overlay in a
				# corner: inspect the center of the lower half as well.
				if y>=SIZE.y*0.52 and x>=SIZE.x*0.12 and x<=SIZE.x*0.88:
					road_changed+=int(differs)
					road_samples+=1
					rgb_luma_bins[0][floori(63.0*a.get_luminance())]=true
					rgb_luma_bins[1][floori(63.0*b.get_luminance())]=true
		var fraction:=float(changed)/samples
		var foreground:=float(road_changed)/road_samples
		if fraction<0.010 or foreground<0.003 or mini(rgb_luma_bins[0].size(),rgb_luma_bins[1].size())<7:
			die("Uniform, unchanged, or sky-only change: %s (%0.4f full, %0.4f foreground)"%[name,fraction,foreground]); return
		metrics[name]={"samples":samples,"changed_fraction":fraction,"lower_center_changed_fraction":foreground}
		baseline.resize(640,360,Image.INTERPOLATE_LANCZOS)
		candidate.resize(640,360,Image.INTERPOLATE_LANCZOS)
		baseline.convert(Image.FORMAT_RGB8)
		candidate.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(baseline,Rect2i(0,0,640,360),Vector2i(0,i*360))
		sheet.blit_rect(candidate,Rect2i(0,0,640,360),Vector2i(640,i*360))
	if sheet.save_png(folder.path_join("comparison-sheet.png"))!=OK:
		die("Cannot save comparison-sheet.png"); return
	var f:=FileAccess.open(folder.path_join("pixel-differences.json"),FileAccess.WRITE)
	if f==null:
		die("Cannot write pixel-differences.json"); return
	f.store_string(JSON.stringify(metrics,"\t")+"\n")
	f.close()
	print("GHATLINE_M111_PAIRS_OK ",NAMES.size())
	quit(0)
