extends Control
## Landscape stop book. Buttons share one action path for native touch, mouse
## and keyboard. No touch-to-mouse emulation is required on the real APK.
const WorldOptions = preload("res://android_m4_world_options.gd")
const Garage = preload("res://android_m4_garage.gd")
const Modes = preload("res://android_m4_modes.gd")
const INK := Color("102224ed")
const LIME := Color("ced997")
const PAPER := Color("fff4dc")
const MUTE := Color("bed0c8")
const TABS := ["Drive", "Garage", "Setup", "World"]

var road: Node
var shell: Control
var modes: RefCounted
var page := 0
var weather_page := 0
const WORLD_ROWS := [["weather", "time", "day"],["particles","traffic","fines"]]
const WORLD_NAMES := [["WEATHER","TIME OF DAY","DAY LENGTH"],["RAIN / SNOW FX","TRAFFIC DENSITY","TRAFFIC FINES"]]
var buttons: Dictionary = {}
var labels: Dictionary = {}
var _base := Control.new()
var _card := Panel.new()
var _plate := Panel.new()
var _touches: Dictionary = {}
var message := ""

func setup(real_road: Node, touch_shell: Control) -> void:
	road = real_road
	shell = touch_shell

func _style(color: Color, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 5
	s.content_margin_right = 5
	return s

func _label(id: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", px)
	_base.add_child(label)
	labels[id] = label
	return label

func _button(id: String, caption: String, primary := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.clip_text = true
	b.add_theme_stylebox_override("normal", _style(LIME if primary else Color("243d40"), Color("668076")))
	b.add_theme_stylebox_override("hover", _style(Color("e3ebae") if primary else Color("345757")))
	b.add_theme_stylebox_override("pressed", _style(Color("bdd37a") if primary else Color("466a60")))
	b.add_theme_color_override("font_color", INK if primary else PAPER)
	b.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	b.add_theme_color_override("font_pressed_color", INK if primary else PAPER)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(_press.bind(id))
	_base.add_child(b)
	buttons[id] = b
	return b

func _ready() -> void:
	name = "M4Menu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_base.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_base)
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _style(INK,Color("527372")))
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", _style(Color("101e20dc")))
	_base.add_child(_plate)
	_base.add_child(_card)
	modes = Modes.new(road)
	_label("kicker",12,LIME)
	_label("title",29,PAPER)
	_label("place",13,MUTE)
	_label("deck",13,LIME)
	var hint := _label("notice",13,MUTE)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in TABS.size(): _button("tab%d"%i,TABS[i])
	for i in 4:
		var key := str(i)
		_label("key"+key,10,LIME)
		_label("value"+key,16,PAPER)
		_button("prev"+key,"‹")
		_button("next"+key,"›")
	_button("buy","Purchase")
	_button("launch","Start drive",true)
	for id in ["kicker","title","place"]: labels[id].mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_reflow)
	_reflow()
	visible = not bool(road.driving)
	refresh()
	var frame_test := preload("res://android_m4_perf.gd").new()
	frame_test.name = "FrameTest"
	frame_test.setup(road)
	add_child(frame_test)

func _rect(node: Control, x: float, y: float, w: float, h: float) -> void:
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)

func _reflow() -> void:
	if not buttons.has("launch"): return
	var zoom := maxf(0.1,minf(size.x / 640.0, size.y / 360.0))
	var extent := size / zoom
	_base.size = extent
	_base.scale = Vector2.ONE * zoom
	var w := minf(415.0,extent.x * 0.57)
	var x := extent.x - w - 14.0
	var y := (extent.y - 340.0) * 0.5
	_rect(_card,x,y,w,340)
	_rect(labels.deck,x+14,y+6,w-28,20)
	var tw := (w - 24.0 - 2.0*(TABS.size()-1))/TABS.size()
	for i in TABS.size(): _rect(buttons["tab%d"%i],x+12+i*(tw+2),y+29,tw,39)
	for i in 4:
		var yy := y+73+i*45
		_rect(labels["key%d"%i],x+16,yy,w-135,16)
		_rect(labels["value%d"%i],x+16,yy+14,w-135,24)
		_rect(buttons["prev%d"%i],x+w-102,yy,43,41)
		_rect(buttons["next%d"%i],x+w-55,yy,43,41)
	_rect(labels.notice,x+15,y+254,w-30,34)
	_rect(buttons.launch,x+12,y+292,w-24,40)
	_rect(buttons.buy,x+12,y+200,w-24,40)
	var plate_w := minf(300,x-26)
	_rect(_plate,12,extent.y-100,plate_w,88)
	_rect(labels.kicker,24,extent.y-96,plate_w-24,20)
	_rect(labels.title,24,extent.y-75,plate_w-24,36)
	_rect(labels.place,24,extent.y-39,plate_w-24,21)

func _process(_delta: float) -> void:
	if road == null: return
	var expected := not bool(road.driving)
	if visible != expected:
		_touches.clear()
		visible = expected
		if expected:
			message = ""
			refresh()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_touches.clear()

func _rowspec(g: Dictionary, m: Dictionary) -> Array:
	if page == 0:
		return [["ACTIVITY",m.label], ["ITINERARY",m.itinerary]] if m.mode == "road_trip" else [["ACTIVITY",m.label]]
	if page == 1:
		return [["VEHICLE",g.vehicle_name], ["ALPINE REGION",g.region_name]]
	if page == 3:
		var ws: Dictionary = WorldOptions.snapshot(road)
		var list := [["CATEGORY",["Climate","Road conditions"][weather_page]]]
		for i in 3:
			list.append([WORLD_NAMES[weather_page][i],ws[WORLD_ROWS[weather_page][i]]])
		return list
	return [["STEERING",["Virtual wheel","Left / right buttons"][shell.steering_mode]],
		["SENSITIVITY",["Low","Normal","High"][shell.sensitivity]],
		["RENDER QUALITY",["Eco","Balanced","Detail"][shell.quality]],
		["SOUND","Full" if shell.sound_level>0.8 else ("Soft" if shell.sound_level>0.0 else "Off")]]

func refresh() -> void:
	var g: Dictionary = Garage.snapshot(road)
	var m: Dictionary = modes.status()
	labels.kicker.text = "GHATLINE   /   ALPINE MOTOR CLUB"
	labels.title.text = g.region_name
	labels.place.text = "%s    ·    %s" % [g.vehicle_name, m.label]
	labels.deck.text = "FIELD GUIDE     /     %02d — %s" % [page+1,TABS[page].to_upper()]
	for i in TABS.size():
		buttons["tab%d"%i].add_theme_stylebox_override("normal",_style(Color("456359") if i==page else Color("243d40"),LIME if i==page else Color("57746e")))
	var spec := _rowspec(g,m)
	for i in 4:
		for prefix in ["key","value"]: labels[prefix+str(i)].visible = i<spec.size()
		for prefix in ["prev","next"]: buttons[prefix+str(i)].visible = i<spec.size()
		if i<spec.size():
			labels["key%d"%i].text = spec[i][0]
			labels["value%d"%i].text = spec[i][1]
			buttons["prev%d"%i].tooltip_text = "Previous "+str(spec[i][0]).to_lower()
			buttons["next%d"%i].tooltip_text = "Next "+str(spec[i][0]).to_lower()
	buttons.buy.visible = page==1 and str(g.purchase_id)!=""
	buttons.buy.text = "Purchase  ·  %d credits" % int(g.purchase_price)
	buttons.launch.text = m.action
	var hint: String = m.hint if page==0 else (g.notice if page==1 else ("Use the category row for climate or road conditions." if page == 3 else "Settings are saved on this phone."))
	if page==0 and road.ticks>0 and m.mode == m.active_mode and not str(m.summary).is_empty():
		hint = m.summary
	if hint.is_empty() and page==1: hint = "Select a vehicle and region while safely parked."
	labels.notice.text = message if not message.is_empty() else hint

func _press(id: String) -> void:
	if road.driving: return
	message = ""
	_touches.clear() # Never carry a second pending tap across page or selection changes.
	if id.begins_with("tab"):
		page = clampi(int(id.right(1)),0,TABS.size()-1)
	elif id == "launch":
		if modes.launch():
			shell.clear_inputs()
			_touches.clear()
			hide()
			return
		message = modes.status().error
	elif id == "buy":
		var g: Dictionary = Garage.snapshot(road)
		if not str(g.purchase_id).is_empty(): message = Garage.buy_vehicle(road,g.purchase_id)
	elif id.begins_with("prev") or id.begins_with("next"):
		var dir := -1 if id.begins_with("prev") else 1
		var i := int(id.right(1))
		if page==0:
			if i==0: modes.cycle_mode(dir)
			elif i==1: modes.cycle_trip(dir)
		elif page==1:
			var g: Dictionary = Garage.snapshot(road)
			if i==0:
				var ids: Array = g.vehicle_ids
				# A pending purchase remains browsable, not stuck on the current car.
				var focus: String = g.purchase_id if str(g.purchase_id)!="" else g.vehicle_id
				message = Garage.choose_vehicle(road,ids[posmod(ids.find(focus)+dir,ids.size())])
			elif i==1:
				var ids: Array = g.region_ids
				message = Garage.choose_region(road,ids[posmod(ids.find(g.region_id)+dir,ids.size())])
		elif page==3:
			if i==0: weather_page = 1-weather_page
			else: message = WorldOptions.cycle(road,WORLD_ROWS[weather_page][i-1],dir)
		else:
			match i:
				0: shell.steering_mode = 1-int(shell.steering_mode)
				1: shell.sensitivity = posmod(int(shell.sensitivity)+dir,3)
				2:
					shell.quality = posmod(int(shell.quality)+dir,3)
					road.apply_android_graphics(shell.quality)
				3:
					var levels := [0.0,0.55,1.0]
					var current := 2 if shell.sound_level>0.8 else (1 if shell.sound_level>0 else 0)
					shell.sound_level = levels[posmod(current+dir,3)]
			shell.clear_inputs()
			shell._save()
	refresh()

func _button_at(p: Vector2) -> String:
	for id in buttons:
		var b: Button = buttons[id]
		if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(p):
			return str(id)
	return ""

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or road.driving: return
	if event is InputEventScreenTouch:
		var key: int = event.index
		var id := _button_at(event.position)
		if event.pressed and not event.canceled:
			if not _touches.has(key): _touches[key]=id
		else:
			var start: String = _touches.get(key,"")
			_touches.erase(key)
			if not event.canceled and start!="" and start==id: _press(id)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if _touches.has(event.index) and _touches[event.index]!=_button_at(event.position):
			_touches[event.index]="" # Cancel after leaving a target; no accidental launch.
		get_viewport().set_input_as_handled()
