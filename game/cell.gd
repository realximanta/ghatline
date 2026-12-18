extends RefCounted
const A = preload("res://alps.gd")
const J = preload("res://junction_layout.gd")
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var boxes := []
var pines := []
var solids := []
var rng := RandomNumberGenerator.new()

func triangle(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y<0:
		normal = -normal
	for v in [a,b,c]:
		verts.append(v)
		normals.append(normal)
		colors.append(tint)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	triangle(a,b,c,tint)
	triangle(a,c,d,tint)

func ribbon(s: float,t: float,l: float,r: float,h: float,color: Color,branch := false) -> void:
	var u := A.spur(s) if branch else 0.0
	var v := A.spur(t) if branch else 0.0
	quad(A.point(s,l+u,h),A.point(t,l+v,h),A.point(t,r+v,h),A.point(s,r+u,h),color)

func box(s: float,x: float,y: float,size: Vector3,tint: Color,tilt := 0.0) -> void:
	var base := Basis(Vector3.UP,s/A.R)*Basis(Vector3.FORWARD,tilt)
	boxes.append([Transform3D(base.scaled_local(size),A.point(s,x,y)),tint])

func beam(a: Vector3,b: Vector3,width: float,height: float,tint: Color) -> void:
	var basis := Basis.looking_at(b-a).scaled_local(Vector3(width,height,a.distance_to(b)+0.04))
	boxes.append([Transform3D(basis,(a+b)*0.5),tint])

func house(s: float,x: float) -> void:
	var wall := [Color("f7ddad"),Color("efe6ce"),Color("c28b56")][rng.randi_range(0,2)] as Color
	var sign_x := signf(x)
	var roof := Color("713b2b") if rng.randf()>0.35 else Color("374757")
	solids.append([A.point(s,x),5.0])
	box(s,x,2.4,Vector3(8,5.5,9),wall)
	box(s,x,4.5,Vector3(8.05,1.5,9.1),Color("80492f"))
	for side in [-1,1]:
		box(s,x+side*2.28,6.0,Vector3(5.4,0.34,10.4),roof,side*0.47)
	for j in range(1,6):
		box(s,x,5.0+0.33*j,Vector3(8.8-j*1.43,0.36,9),Color("6d3c28"))
	box(s+2,x+1,7,Vector3(0.84,2.2,0.83),Color("a49789"))
	for z in [-2.9,0,2.9]:
		for h in [1.2,3.7]:
			box(s+z,x-sign_x*4.04,h,Vector3(0.18,1.44,1.4),Color("503425"))
			box(s+z,x-sign_x*4.15,h,Vector3(0.09,1.2,1.05),Color("334655"))
			box(s+z,x-sign_x*4.2,h,Vector3(0.06,1.2,0.08),wall)
			box(s+z,x-sign_x*4.2,h,Vector3(0.06,0.08,1.05),wall)
	box(s,x-sign_x*4.54,2.62,Vector3(1.2,0.19,8.5),roof)
	box(s,x-sign_x*5.08,3.26,Vector3(0.1,0.12,8.4),roof)
	for k in 17:
		box(s-4+k*0.5,x-sign_x*5.08,2.94,Vector3(0.12,0.64,0.14),roof)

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
	return A.point(s,span*side,height)

func landscape(s: int,t: int,side: int) -> void:
	var previous := ground(s,side,0)
	var next := ground(t,side,0)
	for k in range(1,9):
		var a := ground(s,side,k)
		var b := ground(t,side,k)
		var color := Color(["829656","829656","71874e","586e43","466047","66726b","777f82","b2babe","f1f3f3"][k])
		if a.y-A.altitude(s)>147:
			color = Color("eef4f6")
		quad(previous,next,b,a,color)
		previous = a
		next = b

func pine(s: float,x: float,h: float) -> void:
	if J.blocks(s,x,3.4):
		return
	var p := A.point(s,x)
	solids.append([p,0.27])
	box(s,x,h*0.16,Vector3(0.32,h*0.36,0.32),Color("503e30"))
	var base := Color("1a493c").lightened(rng.randf_range(0,0.12))
	for j in 3:
		var w := h*(0.205-0.04*j)
		pines.append([Transform3D(Basis(Vector3.UP,s+j).scaled_local(Vector3(w,h*0.47,w)),p+Vector3.UP*h*(0.37+0.2*j)),base.lightened(0.045*j)])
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
			ribbon(left,right,rect[2],rect[3],0.024,Color("555856"))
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

func build(id: int) -> void:
	rng.seed = 4440+id
	var patches := J.pavement() if id in [0,1] else []
	for s in range(id*200,id*200+200,5):
		var t := s+5
		var wet := A.wet(s)
		var bridge := A.bridge(s)
		var tunnel := A.tunnel(s)
		var road := Color("343e46" if wet else "46494b")
		if tunnel:
			road = Color("23282d")
		ribbon(s,t,-4.65,4.65,0,road)
		if not patches.is_empty():
			junction_paint(s,t,patches)
		ribbon(s,t,-5.5,5.5,-0.036,Color("a29a86"))
		if s%10==0:
			ribbon(s,s+3,-0.067,0.067,0.016,Color("f8edd1"))
		if not tunnel and not bridge and not wet:
			for track in [-3.1,-1.25,1.25,3.1]:
				ribbon(s,t,track-0.31,track+0.31,0.004,Color("434648"))
		if A.spur(s+2.5)>0:
			ribbon(s,t,-3.5,3.5,-0.022,Color("b49971"),true)
			for lane in [-1,1]:
				ribbon(s,t,lane*1.1-0.3,lane*1.1+0.3,-0.016,Color("9b835e"),true)
		if A.forecourt(s+2.5):
			ribbon(s,t,4.5,27,-0.014,Color("817e76"))
		# Dashed yield line on each departing gravel lane, not the main road.
		if s==int(J.YIELD_LOW) or s==int(J.YIELD_HIGH):
			var side := -1.0 if s==int(J.YIELD_LOW) else 1.0
			for k in 4:
				var base := side*(0.15+0.8*k)
				ribbon(s,s+0.30,minf(base,base+side*0.48),maxf(base,base+side*0.48),0.052,Color.WHITE,true)
		if s in [380,7600]:
			station(s)
		if bridge:
			for k in 6:
				var side := 1 if k%2==0 else -1
				var d := 7+int(absf(sin(s*1.37+k))*76)
				ribbon(s,s+1.3,d*side,d*side+3,-8.94,Color("71aeb4"))
			ribbon(s,t,-140,140,-9,Color("307d90"))
			ribbon(s,t,-5.6,5.6,-0.22,Color("aaa9a0"))
			if s%20==0:
				box(s,0,-5.4,Vector3(6,10.5,2.4),Color("878b89"))
		if s in [1540,8440]:
			portal(s,-1)
		if s in [1800,8760]:
			portal(s,1)
		if tunnel:
			ribbon(s,t,-6.2,6.2,6.4,Color("383e44"))
			ribbon(s,t,-6.5,6.5,6.9,Color("495b45"))
		for side in [-1,1]:
			if s%10==0:
				landscape(s,s+10,side)
			var x: float = side*4.18
			if side<0 or (not J.mouth(s+2.5,2.5) and not A.forecourt(s) and not (0<A.spur(s) and A.spur(s)<9)):
				ribbon(s,t,x-0.07,x+0.07,0.016,Color("faf2d9"))
			if wet:
				ribbon(s,t,side*2-0.56,side*2+0.56,0.006,Color("435361"))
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
			if s%15==0 and (side<0 or (not J.mouth(s,2.0) and not A.forecourt(s) and A.spur(s)==0)):
				box(s,side*5.3,0.43,Vector3(0.17,1.04,0.17),Color("faf4df"))
				box(s,side*5.3,0.72,Vector3(0.19,0.2,0.19),Color("273237"))
			if A.village(s):
				if s%20==0:
					var hx: float = side*rng.randf_range(14,19)
					if J.blocks(s,hx,8.0):
						hx = 36.0
					house(s,hx)
				continue
			if A.forecourt(s) and side>0:
				continue
			if side>0 and A.spur(s)>35:
				pine(s,A.spur(s)+rng.randf_range(11,24),rng.randf_range(6,14))
				if s%15==0:
					pine(s,rng.randf_range(14,A.spur(s)-11),rng.randf_range(5,9))
			if rng.randf()<0.59 and (side<0 or A.spur(s)==0):
				pine(s,side*rng.randf_range(11,28),rng.randf_range(5,14))
