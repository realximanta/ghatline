extends SceneTree
## Checks pixel evidence instead of relying on different PNG metadata or hashes.
const IDS:=["kaveri","nilgiri","satpura","konkan"]
const VIEWS:=["front-three-quarter","driver-eye"]
const SIZE:=Vector2i(1280,720)
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Expected root of before/after capture folders"); quit(1); return
	var out:=args[0]
	var metrics:={}
	for id in IDS:
		for view in VIEWS:
			var name:=String(id)+"-"+String(view)+".png"
			var a:=Image.load_from_file(out.path_join("before").path_join(name))
			var b:=Image.load_from_file(out.path_join("after").path_join(name))
			if a==null or b==null or a.get_size()!=SIZE or b.get_size()!=SIZE:
				printerr("Missing or wrong-size pair: "+name); quit(1); return
			var changed:=0
			var n:=0
			for y in range(2,SIZE.y,4):
				for x in range(2,SIZE.x,4):
					var p:=a.get_pixel(x,y)
					var q:=b.get_pixel(x,y)
					if maxf(absf(p.r-q.r),maxf(absf(p.g-q.g),absf(p.b-q.b)))>0.055:
						changed+=1
					n+=1
			var fraction:=float(changed)/float(n)
			# The vehicle is the only revision target; an identical frame or a
			# change outside the visible car must not pass as a new view.
			if fraction<0.009:
				printerr("No material visible change for %s (%.4f of frame)"%[name,fraction]); quit(1); return
			metrics[name]=fraction
	var f:=FileAccess.open(out.path_join("pixel-differences.json"),FileAccess.WRITE)
	if f==null:
		printerr("Cannot write pair results"); quit(1); return
	f.store_string(JSON.stringify(metrics,"\t")+"\n")
	f.close()
	print("GHATLINE_M91_PAIRS_OK 8")
	quit(0)
