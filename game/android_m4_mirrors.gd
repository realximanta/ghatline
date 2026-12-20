extends Control
## Read-only tap-through cockpit overlay. Reuses the car's existing three
## mirror cameras; no new viewports, world copies or high-cost on-by-default pass.
var road: Node
var touch: Control
var frames := 0
var previous_quality := -1

func setup(scene: Node, overlay: Control) -> void:
	road = scene
	touch = overlay
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	road.kit.set_quality(0) # A phone only spends render passes after opt-in.

func showing_cabin() -> bool:
	return is_instance_valid(road) and is_instance_valid(touch) and road.driving and road.cockpit and not road.walker.on_foot and not touch.more_open and not road.capture

func _process(_delta: float) -> void:
	var cabin := showing_cabin()
	var quality: int = road.kit.quality if cabin else 0
	var show_wipers: bool = cabin and road.kit.wiper > 0
	visible = quality > 0 or show_wipers
	if not visible:
		frames = 0
		previous_quality = -1
		return
	if quality != previous_quality:
		frames = 0
	previous_quality = quality
	if DisplayServer.get_name() != "headless" and quality > 0:
		if quality == 1:
			if frames % 6 == 0:
				road.kit.refresh(0) # Economy: only the rear mirror.
		else:
			road.kit.rear_views() # Stagger all three on the native schedule.
	frames += 1
	queue_redraw()

static func mirror_layout(w: float, q: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if q <= 0:
		return rects
	# Between the GPS at left and the pedals below. Fit even 4:3 landscape.
	var width := minf(w * 0.23, 136.0)
	var rear := Rect2(w - width - 12.0, 112.0, width, width * 0.3)
	rects.append(rear)
	if q > 1:
		var side := Vector2(width * 0.43, width * 0.22)
		var y := rear.end.y + 4.0
		rects.append(Rect2(Vector2(rear.position.x,y),side))
		rects.append(Rect2(Vector2(rear.end.x-side.x,y),side))
	return rects

func _draw() -> void:
	if not showing_cabin() or DisplayServer.get_name() == "headless":
		return
	var factor := maxf(0.1,size.y/360.0)
	var w := size.x/factor
	var rects := mirror_layout(w,road.kit.quality)
	for i in rects.size():
		var r: Rect2 = rects[i]
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
		draw_rect(r.grow(2.0),Color("#172326"))
		draw_set_transform(Vector2(r.end.x,r.position.y)*factor,0,Vector2(-factor,factor))
		draw_texture_rect(road.kit.mirrors[i].get_texture(),Rect2(Vector2.ZERO,r.size),false)
	if road.kit.wiper > 0:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
		var phase: float = (1.0-cos(road.kit.sweep))*0.5
		var axis := Vector2.from_angle(PI+phase*0.99)
		for side in [0.44,0.81]:
			var origin := Vector2(w*float(side),253.0)
			draw_line(origin,origin+axis*82.0,Color("#20282bd4"),2.0,true)
			draw_line(origin+axis*55.0,origin+axis*146.0,Color("#252b2e"),3.5,true)
