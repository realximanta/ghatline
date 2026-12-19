extends SceneTree
const A = preload("res://alps.gd")
const Stream = preload("res://stream.gd")
const Cell = preload("res://cell.gd")
const Scenery = preload("res://m11_scenery.gd")
const Regions = preload("res://m11_regions.gd")
var failures := 0
var checks := 0

func ck(ok: bool, why: String)->void:
	checks += 1
	if not ok:
		failures+=1
		push_error("M11 streaming: "+why)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var s := Stream.new()
	root.add_child(s)
	var max_baseline := 0
	var peak_estimate := 0
	var peak_nodes := 0
	var transitions := 0
	for id: String in Regions.IDS:
		s.reset_region()
		ck(s.active.is_empty() and s.get_child_count()==0 and s.pending.is_empty(),id+": previous world drained")
		A.set_region(id)
		var cells := []
		var nonempty := true
		var complete_data := true
		var clear_lanes := true
		var water_faces := 0
		var level_water := true
		var local_peak := 0
		for n in A.COUNT:
			var c := Cell.new()
			c.build(n)
			nonempty = nonempty and c.verts.size()>500 and c.boxes.size()>0
			complete_data = complete_data and c.verts.size()==c.normals.size() and c.colors.size()==c.verts.size() and c.material_kinds.size()==c.verts.size()
			# Logical sized payload only, not working set or video memory.
			cells.append(c.verts.size()*48+(c.pines.size()+c.boxes.size())*64+c.solids.size()*32)
			if id=="lago_bruma" and n>=2 and n<=10:
				var water := Color("407683")
				for v in range(0,c.verts.size(),3):
					if not c.colors[v].is_equal_approx(water): continue
					water_faces+=1
					for j in 3:
						level_water = level_water and absf(c.verts[v+j].y-Scenery.lake_level())<0.003
			if id=="val_sera": continue # earlier obstacle signatures verify this route.
			for item in c.solids:
				var st:float=A.station(item[0]); var dx:float=A.offset_at(item[0],st); var clearance:float=float(item[1])+1.
				if absf(dx)<4.6+clearance or (A.spur(st)>0.0 and absf(dx-A.spur(st))<3.5+clearance):
					clear_lanes = false
		for center in A.COUNT:
			var payload:=0
			for j in Stream.OFFSETS: payload+=int(cells[posmod(center+j,A.COUNT)])
			local_peak=maxi(local_peak,payload)
		if id=="val_sera": max_baseline=local_peak
		peak_estimate=maxi(peak_estimate,local_peak)
		ck(clear_lanes,id+": authored collision objects leave road lanes unobstructed")
		ck(nonempty and complete_data,id+": all 60 cells have complete surface buffers and scenery")
		ck(local_peak <= max_baseline,id+": worst eight-cell geometry payload not above Val Sera baseline")
		if id=="lago_bruma":
			ck(water_faces>40 and level_water,"lake and bridge inlet meet at one level across cells")
		s.load_at(0,1,true)
		var surface = s.active[0][0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		ck(surface.size()>0 and surface[0].distance_to(A.point(0,-4.65))<0.01,id+": live mesh belongs to selected region rather than old cached cell")
		ck(s.active.size()==8 and s.get_child_count()==8,id+": startup eight cells")
		var covered := true
		var budgeted := true
		for pos in range(1,A.COUNT+1):
			var st:=float(pos)*A.CELL
			var settled:=false
			for frame in 600:
				s.load_at(st,1)
				budgeted=budgeted and s.last_upload_count<=1 and s.pending.size()<=2 and s.active.size()<=8 and s.get_child_count()==s.active.size()
				if s.active.size()==8 and s.pending.is_empty():
					settled=true
					break
				await process_frame
			covered=covered and settled and s.active.has(posmod(pos,A.COUNT))
			transitions+=1
		ck(covered,id+": no gap after complete forward circuit")
		ck(budgeted,id+": normal streaming stays under one upload, 2 jobs and 8 visible cells")
		# Reverse without changing station: old streamer kept the wrong lead cell.
		s.load_at(0,-1,true)
		ck(s.active.has(A.COUNT-4) and not s.active.has(4),id+": reverse lead window updates inside the same cell")
		for node in s.get_children():
			peak_nodes=maxi(peak_nodes,node.get_child_count()+1)
			ck(node.get_child_count()<=2,id+": no region-specific draw node explosion")
		# Initiate a teleport with builds still pending and immediately change region.
		s.load_at(A.LENGTH*0.5)
		ck(not s.pending.is_empty(),id+": switch really exercises in-flight work")
		print("M11 stream ",id," peak logical 8-cell payload bytes=",local_peak)
	s.reset_region()
	A.set_region("val_sera")
	print("M11 stream: ",transitions," boundaries, peak active=",s.peak_active," jobs=",s.peak_jobs," drawing nodes/cell=",peak_nodes," geometry bytes=",peak_estimate)
	ck(s.peak_active==8 and s.peak_jobs<=2,"whole-run budget")
	print("M11 streaming: ",checks-failures,"/",checks," checks")
	if failures==0: print("GHATLINE_M11_STREAM_PASS")
	s.free()
	quit(0 if failures==0 else 1)
