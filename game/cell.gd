extends RefCounted
const AndroidWorld = preload("res://android_m3_world.gd")
var mobile_surface_detail := false
var mobile_alpine_relief := false
const AlpineM4 = preload("res://android_m4_world.gd")
const A = preload("res://alps.gd")
const J = preload("res://junction_layout.gd")
const Regional = preload("res://m11_scenery.gd")
const Landscape = preload("res://m111_landscape.gd")
const Facilities = preload("res://m11_facilities.gd")
const Houses = preload("res://visual/alpine_houses.gd")
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var material_kinds := PackedVector2Array()
var boxes := []
var pines := []
var solids := []
var rng := RandomNumberGenerator.new()

func triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color,kind: float = 0.0) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y<0:
		normal = -normal
	for v in [a,b,c]:
		verts.append(v)
		normals.append(normal)
		colors.append(tint)
		material_kinds.append(Vector2(kind,0.0))

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,kind: float = 0.0) -> void:
	triangle(a,b,c,tint,kind)
	triangle(a,c,d,tint,kind)

func ribbon(s: float,t: float,l: float,r: float,h: float,color: Color,branch := false,kind: float = 0.0) -> void:
	var u := A.spur(s) if branch else 0.0
	var v := A.spur(t) if branch else 0.0
	var first := material_kinds.size()
	# Surface 10 is roadway paint; bright architecture/signs are never worn.
	var painted := mobile_surface_detail and kind == 0.0 and h > 0.0 and h < 0.07 and color.r > 0.8
	var surface_id := 10.0 if painted else kind
	# Distinguish only narrow dashed/edge stripes and the main mineral shoulder.
	# STOP bars, junctions, forecourt and gravel tracks keep their own material.
	var narrow_line := mobile_alpine_relief and painted and not branch and (r-l) <= 0.20
	var shoulder := mobile_alpine_relief and kind == 2.0 and not branch and is_equal_approx(l,-5.5) and is_equal_approx(r,5.5)
	if narrow_line: surface_id = 10.125
	if shoulder: surface_id = 2.125
	quad(A.point(s,l+u,h),A.point(t,l+v,h),A.point(t,r+v,h),A.point(s,r+u,h),color,surface_id)
	if narrow_line or shoulder:
		var left := -1.0 if narrow_line else l
		var right := 1.0 if narrow_line else r
		for j in 6:
			material_kinds[first+j].y = left if j in [0,1,3] else right
	if mobile_surface_detail and kind == 1.0:
		# Signed cross-road distance allows uneven gravel to feather into asphalt
		# on the main carriageway, not on forecourt/junction patches.
		var seam_eligible := not branch and maxf(absf(l),absf(r)) <= 4.65
		if seam_eligible:
			for j in 6:
				material_kinds[first+j].y = l if j in [0,1,3] else r

func box(s: float,x: float,y: float,size: Vector3,tint: Color,tilt := 0.0) -> void:
	var base := Basis(Vector3.UP,s/A.R)*Basis(Vector3.FORWARD,tilt)
	boxes.append([Transform3D(base.scaled_local(size),A.point(s,x,y)),tint])

func beam(a: Vector3,b: Vector3,width: float,height: float,tint: Color) -> void:
	var basis := Basis.looking_at(b-a).scaled_local(Vector3(width,height,a.distance_to(b)+0.04))
	boxes.append([Transform3D(basis,(a+b)*0.5),tint])

func house(s: float,x: float) -> void:
	var wall := [Color("f7ddad"),Color("efe6ce"),Color("c28b56")][rng.randi_range(0,2)] as Color
	var roof := Color("713b2b") if rng.randf()>0.35 else Color("374757")
	solids.append([A.point(s,x),5.0])
	Houses.append_house(self,s,x,wall,roof)

func station(s: float) -> void:
	box(s,16,5.1,Vector3(14,0.6,22),Color("eee9cb"))
	box(s,16,5.45,Vector3(14.1,0.28,22.1),Color("eb5423"))
	for j in [-6,6]:
		box(s+j,16,2.4,Vector3(0.47,4.9,0.48),Color("28424a"))
		box(s+j,16,0.14,Vector3(2,0.3,5),Color("a6a59d"))
		for k in [-1,1]:
			box(s+j+k,16,1,Vector3(1.0,1.8,0.84),Color("e6502e"))
			box(s+j+k,16,1.5,Vector3(1.03,0.45,0.68),Color("192b32"))
		solids.append([A.point(s+j,16),1.9])
	box(s-17,8,3,Vector3(0.35,6,0.35),Color("405158"))
	box(s-17,8,5.4,Vector3(3.2,2.8,0.4),Color("e95327"))
	for row in [[0,0,0.22,1.9],[0.6,0.85,1.25,0.22],[0.48,0.05,1.0,0.22]]:
		box(s-17.24,7.4+row[0],5.4+row[1],Vector3(row[2],row[3],0.09),Color.WHITE)

func ground(s: float,side: int,k: int) -> Vector3:
	var span: float = [5.25,30,56,93,135,188,249,335,425][k]
	var hill := 32*sin(s*0.009+side)+16*sin(s*0.042+side)+7*sin(s*0.078)
	var height: float = [-0.12,-0.16,3,12,32,63,95,154,193][k]
	height += hill*maxf(0,k-2)*0.26
	if side>0:
		span += A.spur(s)*minf(k,1)
	if A.bridge(s) or A.bridge(s-1):
		height -= 14*clampf((5-k)*0.5,0,1)
	if A.tunnel(s) or A.tunnel(s-1):
		height += 35*clampf((5-k)*0.5,0,1)
		if k==0:
			span = 6.3
	var p := A.point(s,span*side,height)
	if A.region_id!="val_sera":
		p = Regional.ground_vertex(p,s,side,k)
	p = Landscape.shape_ground(p,s,side,k)
	return AlpineM4.sculpt(p,s,side,k) if mobile_alpine_relief else p

func landscape(s: int,t: int,side: int) -> void:
	var previous := ground(s,side,0)
	var next := ground(t,side,0)
	for k in range(1,9):
		var a := ground(s,side,k)
		var b := ground(t,side,k)
		var color := Color(["829656","829656","71874e","586e43","466047","66726b","777f82","b2babe","f1f3f3"][k])
		if a.y-A.altitude(s)>147:
			color = Color("eef4f6")
		if A.region_id!="val_sera":
			color = Regional.slope_tint(s,k,side,color)
		color = Landscape.slope_color(s,side,k,a.y-A.altitude(s),color)
		var kind := 5.0 if k>=8 or a.y-A.altitude(s)>147 else (4.0 if k>=5 else 3.0)
		if mobile_alpine_relief and A.region_id=="val_sera":
			# Rock exposed where the road cuts a face; opposite meadow dips into
			# blue-green shadow then rises into a sunlit, wooded far ridge.
			var rise := a.y-previous.y
			if k>=2 and k<=4 and rise>8.5:
				kind=4.0
				color=Color("8b8779").lerp(Color("b8ab95"),clampf((rise-8.5)/30.,0.,1.))
			elif k>=2 and a.y<A.altitude(s)-5.:
				kind=3.0
				color=Color("567763").lerp(Color("7c895d"),clampf((a.y-A.altitude(s)+40.)/44.,0.,1.))
			elif k>=5 and a.y-A.altitude(s)<134.:
				kind=3.0 if k<7 else 4.0
				color=Color("647f70").lerp(Color("909b91"),float(k-5)/3.)
			elif kind==5.0 and a.y-A.altitude(s)<162.:
				color=Color("97a19d")
				kind=4.0
		# The first meadow strip shares the road shoulder's mineral palette.
		# Encode its real lateral distances in the existing packed UV2 stream;
		# the unpaved fork can make this strip wider and non-rectangular.
		var meadow_verge := mobile_alpine_relief and k == 1 and kind == 3.0 and not (A.tunnel(s) or A.tunnel(t) or A.bridge(s) or A.bridge(t))
		var first := material_kinds.size()
		quad(previous,next,b,a,color,3.125 if meadow_verge else kind)
		if meadow_verge:
			var outer_s := 30.0 + (A.spur(s) if side > 0 else 0.0)
			var outer_t := 30.0 + (A.spur(t) if side > 0 else 0.0)
			for j in 6:
				var offset := 5.25 if j in [0,1,3] else (outer_s if j==5 else outer_t)
				material_kinds[first+j].y = offset*float(side)
		if mobile_alpine_relief:
			_face_landscape_up(first)
			_face_landscape_up(first+3)
		previous = a
		next = b
	Landscape.append_treeline(self,s,side)

# Godot expects clockwise front faces. Compatibility negates the authored
# normal on backfaces of our two-sided material: mixed winding had made one
# bank face away from the sun. Swap corners, not coverage or blend weights.
func _face_landscape_up(first: int) -> void:
	var second := first+1
	var third := first+2
	var front := (verts[third]-verts[first]).cross(verts[second]-verts[first])
	if front.dot(normals[first]) >= 0.0:
		return
	var vertex := verts[second]
	var uv := material_kinds[second]
	var normal := normals[second]
	var tint := colors[second]
	verts[second] = verts[third]
	material_kinds[second] = material_kinds[third]
	normals[second] = normals[third]
	colors[second] = colors[third]
	verts[third] = vertex
	material_kinds[third] = uv
	normals[third] = normal
	colors[third] = tint

func pine(s: float,x: float,h: float) -> void:
	if (A.region_id=="val_sera" and J.blocks(s,x,3.4)) or (A.region_id!="val_sera" and Facilities.reserved(A.region_id,s,x,3.4)) or (A.region_id!="val_sera" and A.spur(s)>0 and absf(x-A.spur(s))<5.0):
		return
	var p := A.point(s,x)
	solids.append([p,0.27])
	box(s,x,h*0.16,Vector3(0.32,h*0.36,0.32),Color("503e30"))
	var base := Color("1a493c").lightened(rng.randf_range(0,0.12))
	pines.append([Transform3D(Basis(Vector3.UP,s).scaled_local(Vector3(h*0.205,h*0.87,h*0.205)),p+Vector3.UP*h*0.14),base])
	if mobile_alpine_relief:
		return # M5: flat seven-sided discs appeared lighter than the real grass.
	var shadow := p+Vector3.DOWN*0.067
	for k in 7:
		var a := TAU*k/7
		var b := TAU*(k+1)/7
		triangle(shadow,shadow+Vector3(cos(a)*2.6,0,sin(a)*1.7),shadow+Vector3(cos(b)*2.6,0,sin(b)*1.7),Color("586f43"))

func portal(s: float,edge: int) -> void:
	# The opening is wider than the deck. Cliffs start outside both shoulders.
	for side in [-1,1]:
		box(s,side*7.4,3.8,Vector3(3.8,8.3,2.1),Color("727975"))
		box(s+edge*1.1,side*5.66,3.2,Vector3(0.46,6.7,0.26),Color("e7e4d7"))
		for k in 4:
			box(s+edge*1.27,side*5.63,0.48+k*0.65,Vector3(0.48,0.31,0.08),Color("d56b26"))
		box(s+edge*1.28,side*4.3,6,Vector3(0.4,0.26,0.08),Color("97ef83"))
	box(s,0,7.58,Vector3(19,2.4,2.3),Color("787e7c"))
	box(s+edge*1.17,0,6.42,Vector3(11.8,0.34,0.25),Color("e4e3d1"))
	box(s,0,8.9,Vector3(20,0.4,2.6),Color("454c4d"))
	for i in range(5):
		box(s-edge*(i+1),0,10.4+2.8*i,Vector3(19+3*i,3.2,3.6),Color("555f59").lightened(i*0.04))

func junction_paint(s: float,t: float,patches: Array) -> void:
	# Compose into the streamed cell surface; no extra node or draw per sign line.
	for rect in patches:
		var left := maxf(s,rect[0])
		var right := minf(t,rect[1])
		if right>left:
			ribbon(left,right,rect[2],rect[3],0.024,Color("555856"),false,1.0)
	if s>=J.SIGNAL_S+5 and t<=J.STOP_S-5 and int(s)%10==0:
		ribbon(s,s+2.5,J.SIDE_X-0.07,J.SIDE_X+0.07,0.048,Color("eadfc2"))
	# Main approach mark spans only the corresponding right-hand lane.
	for ls in [J.MAIN_PLUS,J.MAIN_MINUS]:
		if ls>=s and ls<t:
			var side := 1.0 if ls==J.MAIN_PLUS else -1.0
			ribbon(ls-0.18,ls+0.18,minf(side*0.12,side*4.12),maxf(side*0.12,side*4.12),0.051,Color.WHITE)
	# Inbound traffic on the radial connectors uses the high-station half.
	if s==J.SIGNAL_S or s==J.STOP_S:
		ribbon(s,s+J.HALF,J.SIDE_LINE_X-0.18,J.SIDE_LINE_X+0.18,0.055,Color.WHITE)

func build(id: int, mobile_art := false, alpine_relief := false) -> void:
	mobile_surface_detail = mobile_art
	mobile_alpine_relief = alpine_relief
	var old_map: bool = A.region_id=="val_sera"
	rng.seed = 4440+id+(0 if old_map else (1100 if A.region_id=="lago_bruma" else 2400))
	var patches := J.pavement() if old_map and id in [0,1] else []
	var tunnels: Array = [] if old_map else A.tunnel_span_list()
	for s in range(id*200,id*200+200,5):
		var t := s+5
		var wet := A.wet(s)
		var bridge := A.bridge(s)
		var tunnel := A.tunnel(s)
		var road := Color("343e46" if wet else "46494b")
		if tunnel:
			road = Color("23282d")
		ribbon(s,t,-4.65,4.65,0,road,false,1.0)
		if not patches.is_empty():
			junction_paint(s,t,patches)
		ribbon(s,t,-5.5,5.5,-0.036,Color("a29a86"),false,2.0)
		if s%10==0:
			ribbon(s,s+3,-0.067,0.067,0.016,Color("f8edd1"))
		# M4 blends tyre wear into the base asphalt. The old draped 4 mm
		# ribbons have too little depth separation at the mobile far plane.
		if not mobile_alpine_relief and not tunnel and not bridge and not wet:
			for track in [-3.1,-1.25,1.25,3.1]:
				ribbon(s,t,track-0.31,track+0.31,0.004,Color("434648"),false,1.0)
		if A.spur(s+2.5)>0:
			ribbon(s,t,-3.5,3.5,-0.022,Color("b49971"),true,2.0)
			for lane in [-1,1]:
				ribbon(s,t,lane*1.1-0.3,lane*1.1+0.3,-0.016,Color("9b835e"),true,2.0)
		if A.forecourt(s+2.5):
			ribbon(s,t,4.5,27,-0.014,Color("817e76"),false,2.0)
		# Dashed yield line on each departing gravel lane, not the main road.
		if old_map and (s==int(J.YIELD_LOW) or s==int(J.YIELD_HIGH)):
			var side := -1.0 if s==int(J.YIELD_LOW) else 1.0
			for k in 4:
				var base := side*(0.15+0.8*k)
				ribbon(s,s+0.30,minf(base,base+side*0.48),maxf(base,base+side*0.48),0.052,Color.WHITE,true)
		if old_map and s in [380,7600]:
			station(s)
		if bridge:
			var basin_crossing: bool = not old_map and Regional.lake_bridge(s)
			if basin_crossing:
				Regional.append_inlet(self,s,t)
			elif not old_map:
				Regional.append_river(self,s,t)
			else:
				for k in 6:
					var side := 1 if k%2==0 else -1
					var d := 7+int(absf(sin(s*1.37+k))*76)
					ribbon(s,s+1.3,d*side,d*side+3,-8.94,Color("71aeb4"))
				ribbon(s,t,-140,140,-9,Color("307d90"))
			ribbon(s,t,-5.6,5.6,-0.22,Color("aaa9a0"))
			if s%20==0:
				if basin_crossing:
					var pier_height := A.altitude(s)-Regional.lake_level()+1.5
					box(s,0,-0.22-pier_height*0.5,Vector3(6,pier_height,2.4),Color("878b89"))
				else:
					box(s,0,-5.4,Vector3(6,10.5,2.4),Color("878b89"))
		if not old_map:
			Regional.append_features(self,s,t)
			for span in tunnels:
				if s == int(span.x): portal(s, -1)
				if s == int(span.y): portal(s, 1)
		if old_map and s in [1540,8440]:
			portal(s,-1)
		if old_map and s in [1800,8760]:
			portal(s,1)
		if tunnel:
			ribbon(s,t,-6.2,6.2,6.4,Color("383e44"))
			ribbon(s,t,-6.5,6.5,6.9,Color("495b45"))
		for side in [-1,1]:
			if s%10==0:
				landscape(s,s+10,side)
			var x: float = side*4.18
			if side<0 or ((not old_map or not J.mouth(s+2.5,2.5)) and not A.forecourt(s) and not (0<A.spur(s) and A.spur(s)<9)):
				ribbon(s,t,x-0.07,x+0.07,0.016,Color("faf2d9"))
			if wet and not mobile_alpine_relief:
				ribbon(s,t,side*2-0.56,side*2+0.56,0.006,Color("435361"),false,1.0)
			if bridge or tunnel:
				var edge: float = side*5.1
				beam(A.point(s,edge,0.65),A.point(t,edge,0.65),0.24,0.32,Color("d6d5c9"))
				box(s,edge,0.45,Vector3(0.16,1.1,0.18),Color("526169"))
				if bridge:
					beam(A.point(s,edge,1.22),A.point(t,edge,1.22),0.13,0.16,Color("b44829"))
					if s%40==0:
						box(s,edge,4.2,Vector3(0.54,8.6,0.6),Color("ad452b"))
						for delta in [-18,18]:
							beam(A.point(s,edge,8.4),A.point(s+delta,edge,1.2),0.11,0.11,Color("e9e4d9"))
				else:
					quad(A.point(s,side*5.8,-0.4),A.point(t,side*5.8,-0.4),A.point(t,side*5.8,6.6),A.point(s,side*5.8,6.6),Color("454a4f"))
					beam(A.point(s,side*5.64,1.6),A.point(t,side*5.64,1.6),0.1,0.19,Color("f9ae49"))
					box(s,side*3.4,6.18,Vector3(0.31,0.15,2.5),Color("fff3c3"))
				continue
			if s%15==0 and (old_map or not Facilities.reserved(A.region_id,s,side*5.3,0.5)) and (side<0 or ((not old_map or not J.mouth(s,2.0)) and not A.forecourt(s) and A.spur(s)==0)):
				box(s,side*5.3,0.43,Vector3(0.17,1.04,0.17),Color("faf4df"))
				box(s,side*5.3,0.72,Vector3(0.19,0.2,0.19),Color("273237"))
			if A.village(s):
				if s%20==0:
					var hx: float = side*rng.randf_range(14,19)
					if old_map and J.blocks(s,hx,8.0):
						hx = 36.0
					if old_map or (not Facilities.reserved(A.region_id,s,hx,8.0) and (A.spur(s)<=0 or absf(hx-A.spur(s))>10)):
						house(s,hx)
				continue
			if A.forecourt(s) and side>0:
				continue
			if side>0 and A.spur(s)>35:
				pine(s,A.spur(s)+rng.randf_range(11,24),rng.randf_range(6,14))
				if s%15==0:
					pine(s,rng.randf_range(14,A.spur(s)-11),rng.randf_range(5,9))
			if rng.randf()<(0.59 if old_map else (0.44 if A.region_id=="lago_bruma" else 0.21)) and (side<0 or A.spur(s)==0):
				pine(s,side*rng.randf_range(11,28),rng.randf_range(5,14))
	if not old_map:
		Facilities.append_cell(self,A.region_id,id)
	if mobile_art:
		AndroidWorld.decorate(self,id)
	if alpine_relief:
		AlpineM4.dress_cell(self,id)
