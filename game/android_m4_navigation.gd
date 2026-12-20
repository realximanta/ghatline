extends Control
## Touch presentation of the real route graph. It never changes navigation,
## vehicle state or destinations. More > Roadside controls GPS/target selection.
const A := preload("res://alps.gd")
const FAC := preload("res://m11_facilities.gd")
const IVORY := Color("#f2f3e8")
const MINT := Color("#9ef5c9")
const AMBER := Color("#ffc379")
const PANEL := Color("#101f28e9")
const MUTED := Color("#afc4bf")
var road
var touch
var refresh := 0.0
var info := {}
var bounds := Rect2()
var region := ""
var last_view := -1
var map_fits := 0

func setup(scene, controls) -> void:
	road = scene
	touch = controls
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sync()

static func compass(yaw: float) -> String:
	# Positive Godot yaw turns the chassis toward -X (west).
	return ["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(-yaw*4.0/PI),8)]

static func metres(value: float) -> String:
	var n := maxf(0.0,value)
	return "%.1f km" % (n/1000.0) if n>=1000 else "%d m"%roundi(n)

static func objective(scene) -> String:
	match scene.mode_id:
		"career": return str(scene.career.summary()).replace("  |  "," · ")
		"driving_school": return str(scene.school.hud_text()).replace("Press R to retry","Tap Reset to retry")
		"road_trip", "off_road": return str(scene.objectives.summary())
	return ""

static func snapshot(scene) -> Dictionary:
	var nav = scene.nav
	var picked: bool = nav.selected >= 0
	var entry := int(nav.selected if picked else nav.destination)
	var target: String = str(nav.pois[entry][1]) if entry >= 0 and entry < nav.pois.size() else "Finding route"
	var cue: String = str(nav.guidance) if picked else ""
	if cue.is_empty():
		var station := float(nav.station)
		var direction := float(nav.direction)
		var branch := A.spur(station)>2.0 and absf(A.offset_at(scene.sim.position,station)-A.spur(station)) < absf(A.offset_at(scene.sim.position,station))
		var forward := A.heading(station,branch)
		var ahead := A.heading(station+direction*55.0,branch)
		var bend := wrapf(ahead-forward,-PI,PI)
		cue = ("Road bends left" if bend>0 else "Road bends right") if absf(bend)>0.1 else "Follow the road"
	return {"heading":compass(scene.sim.yaw), "target":target, "distance":maxf(nav.distance,0.0),
		"cue":cue, "region":A.region_title(),"selected":picked,"objective":objective(scene),
		"fuel":float(nav.fuel),"mode":int(nav.mode),"notice":str(scene.trip_store.warning)}

func sync() -> void:
	if road==null or touch==null: return
	info = snapshot(road)
	last_view = road.nav.mode
	if region != road.nav.region and not road.nav.points.is_empty():
		region = str(road.nav.region)
		var route: PackedVector2Array = road.nav.points
		bounds = Rect2(route[0],Vector2.ZERO)
		for pt in route: bounds = bounds.expand(pt)
		for ribbon: PackedVector2Array in road.nav.branches:
			for pt in ribbon: bounds = bounds.expand(pt)
		map_fits += 1
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(road) or not is_instance_valid(touch): return
	var show_it: bool = road.driving and not road.walker.on_foot and not touch.more_open and (road.nav.mode!=2 or road.mode_id!="free_roam")
	var changed := visible!=show_it
	visible = show_it
	if not visible: return
	refresh -= delta
	if changed or refresh<=0.0 or last_view!=road.nav.mode:
		refresh = 0.2
		sync()

# Keep the entire panel in the deliberately unused band between the cluster
# at y=14..86 and the wheel starting at y=199 (360-high logical coordinates).
static func panel_rect(w: float, _h: float, view: int, obj: bool) -> Rect2:
	return Rect2(14,91,minf(w*0.48,315.0 if view==1 else 280.0),
		99.0 if view==1 or obj else 52.0)

func _text(s: String, px: Vector2, width: float, size_: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font,px,s,HORIZONTAL_ALIGNMENT_LEFT,width,size_,color)

func _wrapped(s: String, x: float, y: float, width: float, fs: int, count: int) -> void:
	if s.is_empty(): return
	draw_multiline_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,width,fs,count,IVORY,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)

func _map(box: Rect2, factor: float) -> void:
	var nav = road.nav
	if bounds.size.x<1 or bounds.size.y<1: return
	var zoom := minf((box.size.x-11.0)/bounds.size.x,(box.size.y-11.0)/bounds.size.y)
	var origin := box.get_center()-bounds.get_center()*zoom
	draw_rect(box,Color("#20333de0"))
	draw_set_transform(origin*factor,0,Vector2.ONE*zoom*factor)
	# Draw existing packed buffers without cloning or reallocating their
	# 1,201 points for every frame. A region change alone invalidates fit.
	draw_polyline(nav.points,MINT,1.65/zoom,true)
	for branch: PackedVector2Array in nav.branches:
		if branch.size()>1: draw_polyline(branch,AMBER,1.3/zoom,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	if nav.destination>=0 and nav.destination<nav.pois.size():
		var place: Array=nav.pois[nav.destination]
		var pin: Vector2=origin+nav.project(A.point(float(place[2]),FAC.spur_x(place)))*zoom
		draw_circle(pin,3,AMBER)
	var driver: Vector2=origin+nav.project(road.sim.position)*zoom
	draw_circle(driver,3.6,IVORY)
	draw_line(driver,driver+Vector2.UP.rotated(-road.sim.yaw)*7.0,IVORY,1.6)

func _draw() -> void:
	if info.is_empty() or not is_instance_valid(touch): return
	var k := float(touch.ui_scale())
	var box := panel_rect(size.x/k,size.y/k,int(info.mode),not str(info.objective).is_empty())
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*k)
	draw_rect(box,PANEL)
	draw_rect(Rect2(box.position,Vector2(2.2,box.size.y)),MINT)
	var x := box.position.x+9.0
	var y := box.position.y
	var w := box.size.x-16
	if info.mode==1:
		var mini := Rect2(x,y+8.0,minf(91.0,w*0.32),box.size.y-16)
		_map(mini,k)
		x=mini.end.x+7.0
		w=box.end.x-x-5.0
	if info.mode!=2:
		_text("%s  /  %s  ·  %s"%[info.heading,str(info.region).to_upper(),metres(info.distance)],Vector2(x,y+13),w,10,MINT)
		_text(str(info.target),Vector2(x,y+29),w,14,IVORY)
		_text(str(info.cue),Vector2(x,y+44),w,11,MUTED)
		y += 50.0
	if not str(info.objective).is_empty():
		if info.mode==2:
			_text("OBJECTIVE",Vector2(x,y+14),w,10,MINT)
			y+=16.0
		_wrapped(str(info.objective),x,y+12,w,11,3)
	elif info.mode==1:
		_text("Fuel  %.1f L"%info.fuel,Vector2(x,y+15),w,11,AMBER)
