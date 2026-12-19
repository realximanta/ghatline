extends SceneTree
const A = preload("res://alps.gd")
const L = preload("res://m111_landscape.gd")
var errors := 0
var checks := 0

class Survey:
	extends RefCounted
	var pines := []
	func ground(s: float, side: int, k: int) -> Vector3:
		var p := A.point(s,side*[5.25,30.,56.,93.,135.,188.,249.,335.,425.][k],float(k*k)*3.0)
		return L.shape_ground(p,s,side,k)

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)

func _initialize() -> void:
	var region_counts := []
	var ridge_spans := []
	for id: String in ["val_sera","lago_bruma","col_vetro"]:
		A.set_region(id)
		var samples := Survey.new()
		var min_y := INF
		var max_y := -INF
		var peak_in_cell := 0
		var far_from_road := true
		var untouched := true
		var valid_tint := true
		for cell_id in 60:
			var count_at_start := samples.pines.size()
			for station in range(cell_id*200,(cell_id+1)*200,10):
				for side: int in [-1,1]:
					L.append_treeline(samples,station,side)
					for k in [0,1,2]:
						var candidate := A.point(station,side*11.0,4.252)
						untouched = untouched and L.shape_ground(candidate,station,side,k)==candidate
					var h := samples.ground(station,side,7).y-A.altitude(station)
					min_y = minf(min_y,h)
					max_y = maxf(max_y,h)
					var tint := L.slope_color(station,side,7,h,Color.BLACK)
					valid_tint = valid_tint and tint.a==1.0 and tint.get_luminance()>0.15 and tint.get_luminance()<=1.
			peak_in_cell = maxi(peak_in_cell,samples.pines.size()-count_at_start)
		for item in samples.pines:
			var tr: Transform3D = item[0]
			var st := A.station(tr.origin)
			far_from_road = far_from_road and tr.is_finite() and absf(A.offset_at(tr.origin,st))>47.0
			if id=="lago_bruma" and A.offset_at(tr.origin,st)<0.0:
				far_from_road = far_from_road and absf(st-1250.)>865.
		region_counts.append(samples.pines.size())
		ridge_spans.append(roundi(max_y-min_y))
		check(untouched,id+": near-road bands unchanged exactly")
		check(peak_in_cell<=56 and samples.pines.size()>100,id+": bounded foliage instances per 200 m cell")
		check(far_from_road,id+": anchors on outer terrain only; lake basin open")
		check(max_y-min_y>20.0 and max_y<285.0,id+": nonuniform but bounded ridgeline")
		check(valid_tint,id+": linear opaque surface colours")
		var a := Vector3(0,3,0); var b := Vector3(10,10,0); var c := Vector3(10,-2,10); var d := Vector3(0,9,10)
		check(L._surface(a,b,c,d,0.5,0.25).is_equal_approx(a*0.50+b*0.25+c*0.25),id+": left triangle anchored")
		check(L._surface(a,b,c,d,0.25,0.5).is_equal_approx(a*0.50+d*0.25+c*0.25),id+": right triangle anchored")
		for side: int in [-1,1]:
			var p := Vector3(12.,123.,2.)
			check(absf(L.shape_ground(p,0.,side,7).y-L.shape_ground(p,12000.,side,7).y)<0.001,id+": ring seam")
		print("M111_LANDSCAPE ",id," tree instances across 60 cells=",samples.pines.size()," peak/cell=",peak_in_cell," relief at band 7=",roundi(max_y-min_y),"m")
	check(region_counts[0]>region_counts[1] and region_counts[1]>region_counts[2],"distinct regional treeline densities")
	check(ridge_spans[1]<ridge_spans[0] and ridge_spans[0]<ridge_spans[2],"lake / valley / glacial cirque relief")
	A.set_region("val_sera")
	print("M111_LANDSCAPE_CHECKS ",checks," failed=",errors)
	quit(1 if errors else 0)
