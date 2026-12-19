extends Control

const INK := Color("0c161c")
const IVORY := Color("eff2df")
const MINT := Color("a3edab")
const GOLD := Color("ffb761")
const KEYS := [KEY_I,KEY_L,KEY_Z,KEY_V,KEY_X,KEY_J,KEY_G,KEY_F4]
var scene
var sim
var kit
var font := ThemeDB.fallback_font

func _ready() -> void:
	size = Vector2(854,480)
	mouse_filter = MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var i := floori((event.position.x-11)/104)
		if event.position.y>=439 and i>=0 and i<KEYS.size():
			kit.command(KEY_K if i==0 and sim.running else KEYS[i],sim)

func label_at(p: Vector2, value: String, px: int, tint := IVORY, width := 100) -> void:
	draw_string(font,p-Vector2(width/2.0,0),value,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)

func dial(p: Vector2, value: float, maximum: float, title: String) -> void:
	draw_circle(p,57,Color("33424a"))
	draw_circle(p,54,INK)
	var angle := 4.6*clampf(value/maximum,0,1)
	draw_arc(p,47,2.41,7.01,48,Color("45555e"),4,true)
	draw_arc(p,47,2.41,2.41+angle,48,MINT,4,true)
	for i in 21:
		var v := Vector2.from_angle(2.41+4.6*i/20)
		draw_line(p+v*38,p+v*(44 if i%5==0 else 40),IVORY,1.5,true)
	var needle := Vector2.from_angle(2.41+angle)
	draw_line(p+needle*32,p+needle*51,GOLD,3,true)
	label_at(p+Vector2(0,6),str(roundi(value)),21)
	label_at(p+Vector2(0,24),title,11,MINT)

func mirror(i: int, rect: Rect2) -> void:
	draw_rect(rect.grow(5),INK)
	draw_set_transform(rect.position+Vector2(rect.size.x,0),0,Vector2(-1,1))
	draw_texture_rect(kit.mirrors[i].get_texture(),Rect2(Vector2.ZERO,rect.size),false)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not visible or not sim:
		return
	if kit.quality>0:
		mirror(0,Rect2(308,10,238,64))
		mirror(1,Rect2(5,219,108,61))
		mirror(2,Rect2(741,219,108,61))
	var sweep: float = (1-cos(kit.sweep))*0.5
	for offset in [0,347]:
		var origin := Vector2(367+offset,335)
		var vector := Vector2.from_angle(PI+0.99*sweep)
		draw_line(origin,origin+vector*158,INK,4,true)
		draw_line(origin+vector*107,origin+vector*315,Color("20282a"),7,true)
	draw_rect(Rect2(0,331,854,149),Color("16242b"))
	draw_rect(Rect2(0,331,854,2),Color("849992"))
	dial(Vector2(291,384),absf(sim.speed)*3.6,180,"km/h")
	dial(Vector2(563,384),sim.rpm,float(scene.vehicle_profile.redline)+550.0,"RPM")
	label_at(Vector2(427,358),String(scene.vehicle_profile.display_name).to_upper(),12,MINT)
	label_at(Vector2(427,400),["R","N","1","2","3","4","5"][sim.gear+1],38)
	label_at(Vector2(427,423),"%06.2f km" % (kit.odometer/1000),14)
	label_at(Vector2(114,364),"ENGINE ON" if sim.running else "I   START ENGINE",16,MINT if sim.running else GOLD,200)
	label_at(Vector2(114,389),"AUTO CLUTCH" if sim.assist else "MANUAL CLUTCH",12,IVORY,190)
	label_at(Vector2(114,414),"%s    /    %d FPS" % [sim.surface,Engine.get_frames_per_second()],14,IVORY,200)
	label_at(Vector2(737,360),"CLUTCH     BRAKE     GAS",12,IVORY,205)
	for i in 3:
		var x := 653+i*63
		draw_rect(Rect2(x,374,44,8),Color("43505a"))
		draw_rect(Rect2(x,374,44*[1-sim.clutch,scene.braking,sim.throttle][i],8),MINT)
	label_at(Vector2(737,415),"C  View     /     Esc  Menu",13,IVORY,210)
	var labels := ["K  Stop" if sim.running else "I  Start",["L  Lights","L  Low","L  High"][kit.lights],"Z  Left","V  Hazard","X  Right",["J  Wipe","J  Slow","J  Fast"][kit.wiper],"G  Horn",["F4  Off","F4  Eco","F4  High"][kit.quality]]
	var active := [sim.running,kit.lights>0,kit.signal_dir in [-1,2] and kit.flash,kit.signal_dir==2,kit.signal_dir in [1,2] and kit.flash,kit.wiper>0,kit.horn.playing,kit.quality>0]
	for i in 8:
		draw_rect(Rect2(11+i*104,440,100,34),Color("355647") if active[i] else INK)
		label_at(Vector2(61+i*104,462),labels[i],14,MINT if active[i] else IVORY)
